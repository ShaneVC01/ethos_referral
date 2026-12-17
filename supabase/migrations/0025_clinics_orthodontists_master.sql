-- Master data: the branches and orthodontists listed on the Ethos website referral form, keyed by the codes the tracker uses.
-- Production held none, so the tracker import left every referral without a clinic or orthodontist.
-- Safe to run twice: rows are added only when the code is not there yet, and the link step only fills blanks.
-- "Nearest to patient" and "Next available" are not rows. They are flags on the referral (preferred_clinic_is_nearest,
-- preferred_orthodontist_is_next_available), so no clinic or roster list ever shows them as a place or a person.

insert into public.clinics (code, name) values
  ('BP',   'Browns Plains'),
  ('CAR',  'Carindale'),
  ('CLAY', 'Clayfield'),
  ('CLE',  'Cleveland'),
  ('FH',   'Ferny Hills'),
  ('LOG',  'Loganholme'),
  ('NL',   'North Lakes'),
  ('RED',  'Redcliffe'),
  ('TWG',  'Toowong'),
  ('COO',  'Upper Coomera'),
  ('UMG',  'Upper Mt Gravatt'),
  ('TSV',  'Townsville'),
  ('NOO',  'Noosa')
on conflict (code) do nothing;

-- Notes mark the codes matched by initials only. Staff confirm them in Settings, Lookups.
insert into public.orthodontists (short_code, full_name, notes) values
  ('KSF',  'Kent Farmer',         'Code matched by initials from the tracker. Confirm.'),
  ('MAT',  'Marcus Tod',          'Code matched by initials from the tracker. Confirm.'),
  ('SP',   'Shari Prove',         null),
  ('AC',   'Anna Chang',          null),
  ('KB',   'Kate Barker',         null),
  ('CO''S','Catherine O''Shea',   null),
  ('OR',   'Oscar Renison',       null),
  ('TL',   'Ting Lin',            null),
  ('MN',   'Melissa Nguyen',      'Code matched by initials from the tracker. Confirm it is not NM.'),
  ('JD',   'Julia Dando',         null),
  ('NM',   'Nadine McGiffin',     'Code matched by initials from the tracker. Confirm it is not MN.'),
  ('KC',   'Keith Chan',          'Code matched by initials from the tracker. Confirm.'),
  ('KT',   'Katherine Thompson',  'Code matched by initials from the tracker. Confirm.'),
  ('ZS',   'Zak Sullivan',        null),
  ('KKL',  'Kwok Ki Ling',        'Placeholder code: not seen in the tracker yet. Change it to the tracker code.')
on conflict (short_code) do nothing;

-- Link referrals already imported. The import kept the tracker code it could not match in each row's message, and each
-- row points at its referral. Only blanks are filled, "nearest" and "next available" referrals are left alone, and codes
-- that match nothing (typing slips in the tracker) stay blank. updated_at is held so the referrals do not all read as edited today.
alter table public.referrals disable trigger referrals_updated_at;

with codes as (
  select ir.referral_id,
         (regexp_match(ir.message, 'Clinic code "([^"]*)"'))[1]       as clinic_code,
         (regexp_match(ir.message, 'Orthodontist code "([^"]*)"'))[1] as ortho_code
  from public.import_rows ir
  where ir.referral_id is not null
    and ir.result = 'new'
    and (ir.message like '%Clinic code%' or ir.message like '%Orthodontist code%')
)
update public.referrals r
set preferred_clinic_id = c.id
from codes x
join public.clinics c on upper(c.code) = upper(btrim(x.clinic_code))
where r.id = x.referral_id
  and r.preferred_clinic_id is null
  and not r.preferred_clinic_is_nearest;

with codes as (
  select ir.referral_id,
         (regexp_match(ir.message, 'Orthodontist code "([^"]*)"'))[1] as ortho_code
  from public.import_rows ir
  where ir.referral_id is not null
    and ir.result = 'new'
    and ir.message like '%Orthodontist code%'
)
update public.referrals r
set preferred_orthodontist_id = o.id
from codes x
join public.orthodontists o on upper(replace(o.short_code, ' ', '')) = upper(replace(btrim(x.ortho_code), ' ', ''))
where r.id = x.referral_id
  and r.preferred_orthodontist_id is null
  and not r.preferred_orthodontist_is_next_available;

alter table public.referrals enable trigger referrals_updated_at;
