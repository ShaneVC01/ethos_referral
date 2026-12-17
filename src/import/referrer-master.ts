/**
 * Referrer Master import ("Ethos_Referrer_Master_20261113"). Reads these tabs into one referrer list:
 *  - Referrer Master: one row per professional, keyed on Referrer ID (R####).
 *  - Practices: keyed on name and postcode. Each professional is joined to their practice by name.
 *  - Other Sources: Website, Family Member, Staff, BBC ... Type "Other source", keyed on the Edge name.
 *  - Patient Referrers: previous patients who referred someone. Type "Patient referrer", keyed on the Edge name.
 *  - Referral Detail: Edge referral history, attached by Referrer ID or, for the two kinds above, by Edge name. The
 *    patients who were referred are never kept: only their Edge patient reference is.
 */
import { digitsOnly } from '../domain';
import type { Practice, Referrer, ReferrerHistory } from '../domain';
import { buildMaps } from './tracker';
import { cellText, codeKey, hashString, headerKey, isBlankRow, parseDateCell, parsePhoneCell } from './normalise';
import type { CellValue, LookupContext, MasterSource, MasterSourceHistory, SheetInput, UnmatchedCode } from './types';

export interface ReferrerMasterResult {
  referrers: Referrer[];
  practices: Practice[];
  history: ReferrerHistory[];
  /** Other Sources and Patient Referrers tabs: part of the same referrer list, with their own types. */
  sources: MasterSource[];
  /** Edge history for those sources, found through the Edge name on the Referral Detail tab. */
  sourceHistory: MasterSourceHistory[];
  /** Rows skipped because the Referrer ID was missing or malformed. */
  skippedReferrers: number;
  /** Referrers whose Current Practice is blank, not on the Practices tab, or on it more than once with no postcode to tell them apart. They stay unlinked. */
  unlinkedPractice: number;
  /** History rows with no Referrer ID that match no Other source or Patient referrer either. Not imported. */
  historyWithoutReferrer: number;
  unmatched: UnmatchedCode[];
  /** Tabs read, with row counts. */
  tabs: Array<{ name: string; rows: number }>;
}

function col(header: CellValue[], name: string): number {
  const target = name.toLowerCase();
  return header.findIndex((h) => headerKey(h) === target || headerKey(h).startsWith(target));
}

function get(row: CellValue[], i: number): CellValue {
  return i < 0 ? undefined : row[i];
}

function sheetByName(sheets: SheetInput[], name: string): SheetInput | undefined {
  return sheets.find((s) => s.name.trim().toLowerCase() === name.toLowerCase());
}

/** Practice names compare without case, punctuation or spacing differences ("A & B Dental" and "a b dental"). */
const nameKey = (s: string) => s.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();

function textOrNull(v: CellValue): string | null {
  const t = cellText(v);
  return t && t.toLowerCase() !== 'none' ? t : null;
}

function intOf(v: CellValue): number {
  const n = Number(cellText(v).replace(/[^\d.-]/g, ''));
  return Number.isFinite(n) && n >= 0 ? Math.round(n) : 0;
}

const edgeKey = (s: string) => s.trim().toLowerCase();

/** "Family Member (Other)" to "Family Member", "Jane Citizen (Patient)" to "Jane Citizen". */
const stripEdgeSuffix = (s: string) => s.replace(/\s*\((other|patient)\)\s*$/i, '').trim();

export function parseReferrerMaster(sheets: SheetInput[], ctx: LookupContext): ReferrerMasterResult {
  const maps = buildMaps(ctx);
  const unmatched: UnmatchedCode[] = [];
  const tabs: ReferrerMasterResult['tabs'] = [];

  // Practices first, so referrers can point at them.
  const practices: Practice[] = [];
  const practiceByKey = new Map<string, string>();
  const practicesByName = new Map<string, Array<{ id: string; postcode: string | null }>>();
  const practiceSheet = sheetByName(sheets, 'Practices');
  if (practiceSheet) {
    const h = practiceSheet.rows[0] ?? [];
    const iName = col(h, 'practice');
    const iSegment = col(h, 'segment');
    const iSuburb = col(h, 'suburb');
    const iState = col(h, 'state');
    const iPost = col(h, 'postcode');
    const iPhone = col(h, 'phone');
    const iEmail = col(h, 'email');
    let n = 0;
    for (const row of practiceSheet.rows.slice(1)) {
      if (isBlankRow(row)) continue;
      const name = cellText(get(row, iName));
      if (!name) continue;
      n++;
      const postcode = textOrNull(get(row, iPost));
      const id = `prac_${hashString(`${name.toLowerCase()}|${postcode ?? ''}`)}`;
      if (practiceByKey.has(`${name.toLowerCase()}|${postcode ?? ''}`)) continue;
      practiceByKey.set(`${name.toLowerCase()}|${postcode ?? ''}`, id);
      practices.push({
        id,
        name,
        address: null,
        segment: cellText(get(row, iSegment)),
        suburb: textOrNull(get(row, iSuburb)),
        state: textOrNull(get(row, iState)),
        postcode,
        phone: parsePhoneCell(get(row, iPhone)).phone,
        email: textOrNull(get(row, iEmail)),
      });
      const sameName = practicesByName.get(nameKey(name)) ?? [];
      sameName.push({ id, postcode });
      practicesByName.set(nameKey(name), sameName);
    }
    tabs.push({ name: practiceSheet.name, rows: n });
  }

  // Referrers.
  const referrers: Referrer[] = [];
  const referrerIds = new Set<string>();
  let skippedReferrers = 0;
  let unlinkedPractice = 0;
  const master = sheetByName(sheets, 'Referrer Master');
  if (master) {
    const h = master.rows[0] ?? [];
    const iId = col(h, 'referrer id');
    const iSeg = col(h, 'segment');
    const iType = col(h, 'professional type');
    const iPractice = col(h, 'current practice');
    const iFirst = col(h, 'first name');
    const iLast = col(h, 'last name');
    const iAddr1 = col(h, 'address 1');
    const iAddr2 = col(h, 'address 2');
    const iSuburb = col(h, 'suburb');
    const iState = col(h, 'state');
    const iPost = col(h, 'postcode');
    const iPhone = col(h, 'phone');
    const iEmail = col(h, 'email');
    const iStatus = col(h, 'edge record status');
    const iFy27 = col(h, 'fy27 ytd');
    const iTotal = col(h, 'referrals (all recorded)');
    const iStarted = col(h, 'started');
    const iLastRef = col(h, 'last referral');
    const iClinic = col(h, 'primary ethos clinic');
    const iOrtho = col(h, 'primary orthodontist');
    let n = 0;
    for (const row of master.rows.slice(1)) {
      if (isBlankRow(row)) continue;
      n++;
      const id = cellText(get(row, iId));
      if (!/^R\d+$/.test(id) || referrerIds.has(id)) {
        skippedReferrers++;
        continue;
      }
      referrerIds.add(id);
      const practiceName = cellText(get(row, iPractice));
      const postcode = textOrNull(get(row, iPost));
      // The practice is found by its name. The referrer's own postcode is only used to choose between practices that share a name,
      // because a referrer's address often differs from the practice's. A name on no practice leaves the referrer unlinked:
      // no practice is invented from a referrer row, so the same practice can never be added twice.
      const sameName = practicesByName.get(nameKey(practiceName)) ?? [];
      const practiceId = sameName.length === 1 ? sameName[0].id : sameName.find((p) => p.postcode === postcode)?.id ?? null;
      if (!practiceId) unlinkedPractice++;
      const clinicCode = cellText(get(row, iClinic));
      let primaryClinicId: string | null = null;
      if (clinicCode) {
        primaryClinicId = maps.clinics.get(codeKey(clinicCode)) ?? null;
        if (!primaryClinicId) unmatched.push({ kind: 'clinic', value: clinicCode, sheet: master.name, rowNumber: n + 1 });
      }
      const orthoCode = cellText(get(row, iOrtho));
      let primaryOrthodontistId: string | null = null;
      if (orthoCode) {
        primaryOrthodontistId = maps.orthos.get(codeKey(orthoCode)) ?? null;
        if (!primaryOrthodontistId) unmatched.push({ kind: 'ortho', value: orthoCode, sheet: master.name, rowNumber: n + 1 });
      }
      const first = cellText(get(row, iFirst));
      const last = cellText(get(row, iLast));
      const addressParts = [textOrNull(get(row, iAddr1)), textOrNull(get(row, iAddr2)), textOrNull(get(row, iSuburb)), textOrNull(get(row, iState)), postcode]
        .filter((p): p is string => !!p);
      referrers.push({
        id,
        segment: cellText(get(row, iSeg)) || 'Unassigned',
        type: cellText(get(row, iType)) || 'Unknown',
        practiceId,
        title: null,
        firstName: first,
        lastName: last,
        phone: parsePhoneCell(get(row, iPhone)).phone,
        email: textOrNull(get(row, iEmail)),
        address: addressParts.length ? addressParts.join(', ') : null,
        primaryClinicId,
        primaryOrthodontistId,
        fyReferrals: intOf(get(row, iFy27)),
        totalReferrals: intOf(get(row, iTotal)),
        totalStarted: intOf(get(row, iStarted)),
        lastReferralAt: parseDateCell(get(row, iLastRef)),
        active: !/inactive|resigned|closed/i.test(cellText(get(row, iStatus))),
      });
    }
    tabs.push({ name: master.name, rows: n });
  }

  // Other Sources and Patient Referrers: more entries in the same referrer list, keyed on the Edge name (they have no Referrer ID).
  const sources: MasterSource[] = [];
  const sourceKeys = new Set<string>();
  const clinicOf = (code: string, sheet: string, rowNumber: number): string | null => {
    if (!code) return null;
    const id = maps.clinics.get(codeKey(code)) ?? null;
    if (!id) unmatched.push({ kind: 'clinic', value: code, sheet, rowNumber });
    return id;
  };
  const otherSheet = sheetByName(sheets, 'Other Sources');
  if (otherSheet) {
    const h = otherSheet.rows[0] ?? [];
    const iCat = col(h, 'category');
    const iSrc = col(h, 'source (as in edge)');
    const iTotal = col(h, 'referrals (all recorded)');
    const iFy = col(h, 'fy27 ytd');
    const iStarted = col(h, 'started');
    let n = 0;
    otherSheet.rows.slice(1).forEach((row) => {
      if (isBlankRow(row)) return;
      const edgeName = cellText(get(row, iSrc));
      const category = cellText(get(row, iCat));
      // The tab ends with a Total row and a note: neither has a category, and Total is not a source.
      if (!edgeName || !category || edgeName.toLowerCase() === 'total' || sourceKeys.has(edgeKey(edgeName))) return;
      n++;
      sourceKeys.add(edgeKey(edgeName));
      sources.push({
        edgeName,
        kind: 'source',
        firstName: '',
        lastName: stripEdgeSuffix(edgeName),
        segment: /unnamed professional/i.test(category) ? 'Unnamed professional' : '',
        fyReferrals: intOf(get(row, iFy)),
        totalReferrals: intOf(get(row, iTotal)),
        totalStarted: intOf(get(row, iStarted)),
        lastReferralAt: null,
        primaryClinicId: null,
      });
    });
    tabs.push({ name: otherSheet.name, rows: n });
  }
  const patientSheet = sheetByName(sheets, 'Patient Referrers');
  if (patientSheet) {
    const h = patientSheet.rows[0] ?? [];
    const iName = col(h, 'patient referrer');
    const iSeg = col(h, 'segment');
    const iTotal = col(h, 'referrals (all recorded)');
    const iFy = col(h, 'fy27 ytd');
    const iStarted = col(h, 'started');
    const iLast = col(h, 'last referral');
    const iClinic = col(h, 'primary ethos clinic');
    let n = 0;
    patientSheet.rows.slice(1).forEach((row, idx) => {
      if (isBlankRow(row)) return;
      const edgeName = cellText(get(row, iName));
      if (!edgeName || sourceKeys.has(edgeKey(edgeName))) return;
      n++;
      sourceKeys.add(edgeKey(edgeName));
      const words = stripEdgeSuffix(edgeName).split(/\s+/).filter(Boolean);
      const lastName = words.pop() ?? '';
      if (!lastName) return;
      sources.push({
        edgeName,
        kind: 'patient',
        firstName: words.join(' '),
        lastName,
        segment: cellText(get(row, iSeg)),
        fyReferrals: intOf(get(row, iFy)),
        totalReferrals: intOf(get(row, iTotal)),
        totalStarted: intOf(get(row, iStarted)),
        lastReferralAt: parseDateCell(get(row, iLast)),
        primaryClinicId: clinicOf(cellText(get(row, iClinic)), patientSheet.name, idx + 2),
      });
    });
    tabs.push({ name: patientSheet.name, rows: n });
  }

  // Edge referral history. Names are not kept.
  const history: ReferrerHistory[] = [];
  const sourceHistory: MasterSourceHistory[] = [];
  let historyWithoutReferrer = 0;
  const detail = sheetByName(sheets, 'Referral Detail');
  if (detail) {
    const h = detail.rows[0] ?? [];
    const iPatientId = col(h, 'patient id');
    const iDate = col(h, 'referral date');
    const iStarted = col(h, 'started');
    const iStatus = col(h, 'patient status');
    const iRefId = col(h, 'referrer id');
    const iEdgeName = col(h, 'referrer (as in edge)');
    const iClinic = col(h, 'ethos clinic');
    const iOrtho = col(h, 'orthodontist');
    let n = 0;
    detail.rows.slice(1).forEach((row, idx) => {
      if (isBlankRow(row)) return;
      n++;
      const referrerId = cellText(get(row, iRefId));
      const edgeName = cellText(get(row, iEdgeName));
      const isProfessional = /^R\d+$/.test(referrerId);
      if (!isProfessional && !sourceKeys.has(edgeKey(edgeName))) {
        historyWithoutReferrer++;
        return;
      }
      const receivedOn = parseDateCell(get(row, iDate));
      if (!receivedOn) return;
      const clinicCode = cellText(get(row, iClinic));
      const orthoCode = cellText(get(row, iOrtho));
      const orthoId = orthoCode ? maps.orthos.get(codeKey(orthoCode)) ?? null : null;
      if (orthoCode && !orthoId) unmatched.push({ kind: 'ortho', value: orthoCode, sheet: detail.name, rowNumber: idx + 2 });
      if (!isProfessional) {
        sourceHistory.push({
          edgeName,
          receivedOn,
          edgePatientRef: textOrNull(get(row, iPatientId)),
          clinicId: clinicCode ? maps.clinics.get(codeKey(clinicCode)) ?? null : null,
          orthodontistId: orthoId,
          booked: cellText(get(row, iStarted)).toUpperCase() === 'Y',
          notes: textOrNull(get(row, iStatus)),
        });
        return;
      }
      history.push({
        id: `rh_${hashString(`${idx}|${referrerId}`)}`,
        referrerId,
        receivedOn,
        edgePatientRef: textOrNull(get(row, iPatientId)),
        clinicId: clinicCode ? maps.clinics.get(codeKey(clinicCode)) ?? null : null,
        orthodontistId: orthoId,
        booked: cellText(get(row, iStarted)).toUpperCase() === 'Y',
        notes: textOrNull(get(row, iStatus)),
      });
    });
    tabs.push({ name: detail.name, rows: n });
  }

  // Digits are checked here so a bad phone never reaches the database as text.
  for (const r of referrers) if (r.phone && !digitsOnly(r.phone)) r.phone = null;

  return { referrers, practices, history, sources, sourceHistory, skippedReferrers, unlinkedPractice, historyWithoutReferrer, unmatched, tabs };
}
