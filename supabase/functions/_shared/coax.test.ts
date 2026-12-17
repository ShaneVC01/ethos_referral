// Run with: deno test supabase/functions/_shared/coax.test.ts (not run yet: Deno is not installed on the build machine)
import { assertEquals, assertThrows } from 'jsr:@std/assert@1';
import { pathFromNextUrl, pollPlan, redact, suggestClinic, toCoaxPhone } from './coax.ts';
import { buildSendBody, classifyCoaxResponse, classifyTakeSkip, type Claim } from './coax_send.ts';

Deno.test('phone: 04 mobiles become E.164, anything else is refused', () => {
  assertEquals(toCoaxPhone('0412 345 678'), '+61412345678');
  assertEquals(toCoaxPhone('0412345678'), '+61412345678');
  assertEquals(toCoaxPhone('+61412345678'), '+61412345678');
  assertEquals(toCoaxPhone('12345'), null);
  assertEquals(toCoaxPhone('0712345678'), null);
  assertEquals(toCoaxPhone(null), null);
});

Deno.test('redact: removes phone digits and the key', () => {
  const out = redact('failed for 0412345678 with key abc123SECRET', 'abc123SECRET');
  assertEquals(out.includes('0412345678'), false);
  assertEquals(out.includes('abc123SECRET'), false);
});

Deno.test('next page: only the pinned host is followed', () => {
  assertEquals(pathFromNextUrl('https://api.coax.com.au/api/v2/message/enquiries?page=2&status=open'), '/api/v2/message/enquiries?page=2&status=open');
  assertThrows(() => pathFromNextUrl('https://evil.example.com/api/v2/message/enquiries?page=2'));
});

const clinics = [
  { id: 'umg', code: 'UMG', name: 'Upper Mt Gravatt', phone: '0730000001', address: '12 Logan Road Upper Mt Gravatt' },
  { id: 'twg', code: 'TWG', name: 'Toowong', phone: '0730000002', address: '5 Sherwood Road Toowong' },
];

Deno.test('matcher: phone beats name, names must be unique, no guess on a tie', () => {
  assertEquals(suggestClinic({ name: 'Front desk', address: null, number: '+61730000002' }, clinics), 'twg');
  assertEquals(suggestClinic({ name: 'Ethos Upper Mt Gravatt', address: null, number: null }, clinics), 'umg');
  assertEquals(suggestClinic({ name: 'Ethos', address: null, number: null }, clinics), null);
  assertEquals(suggestClinic({ name: 'Somewhere', address: '5 Sherwood Road Toowong QLD', number: null }, clinics), 'twg');
});

Deno.test('poll plan: a complete list makes missing enquiries vanished', () => {
  const listed = new Set(['a']);
  assertEquals(pollPlan(['a', 'b'], listed, true), { listed: ['a'], vanished: ['b'], deferred: [] });
});

Deno.test('poll plan: a partial list defers missing enquiries and never closes them', () => {
  const listed = new Set(['a']);
  assertEquals(pollPlan(['a', 'b'], listed, false), { listed: ['a'], vanished: [], deferred: ['b'] });
});


Deno.test('coax response: a 2xx with a message id and an enquiry id is sent', () => {
  const out = classifyCoaxResponse(200, { success: true, body: { id: 'm1', enquiry_id: 'e1' } });
  assertEquals(out.ok, true);
  if (out.ok) assertEquals([out.coaxId, out.enquiryId], ['m1', 'e1']);
});

Deno.test('coax response: a 2xx without an enquiry id is unknown, never failed', () => {
  const out = classifyCoaxResponse(200, { success: true, body: { id: 'm1' } });
  assertEquals(out.ok, false);
  if (!out.ok) assertEquals(out.unknown, true);
});

Deno.test('coax response: a refusal is failed, a 5xx is unknown, other 4xx are failed', () => {
  const refused = classifyCoaxResponse(200, { success: false });
  assertEquals(refused.ok === false && refused.unknown, false);
  const server = classifyCoaxResponse(503, null);
  assertEquals(server.ok === false && server.unknown, true);
  const client = classifyCoaxResponse(422, null);
  assertEquals(client.ok === false && client.unknown, false);
});

Deno.test('take skip: each refusal reason maps to a plain status and message', () => {
  assertEquals(classifyTakeSkip('no_location').status, 'failed');
  assertEquals(classifyTakeSkip('invalid_mobile').status, 'failed');
  assertEquals(classifyTakeSkip('texting_off').status, 'failed');
  assertEquals(classifyTakeSkip('already_sending').status, 'unknown');
  assertEquals(classifyTakeSkip(undefined).status, 'unknown');
});

Deno.test('coax response: 429 is failed with the busy message, so a staff retry is safe', () => {
  const out = classifyCoaxResponse(429, null);
  assertEquals(out.ok === false && out.unknown, false);
  if (!out.ok) assertEquals(out.error, 'Coax is busy. Nothing was sent. Try again shortly.');
});

const claim: Claim = { id: 'sms-1', to: '0412345678', body: 'Hello', coaxLocationId: 'loc-1', name: 'Jane Smith', email: 'jane@example.com' };

Deno.test('send body: name and email are sent when held, the mobile is the only required field', () => {
  assertEquals(buildSendBody(claim, '+61412345678'), {
    message: 'Hello', phone: '+61412345678', name: 'Jane Smith', email: 'jane@example.com',
    business_location_id: 'loc-1', meta: { sms_message_id: 'sms-1' },
  });
  const bare = buildSendBody({ ...claim, name: null, email: null }, '+61412345678');
  assertEquals('name' in bare || 'email' in bare, false);
  assertEquals(bare.phone, '+61412345678');
});

Deno.test('send body: a blank name or an implausible email is left out, never sent', () => {
  const body = buildSendBody({ ...claim, name: '   ', email: 'not-an-email' }, '+61412345678');
  assertEquals('name' in body, false);
  assertEquals('email' in body, false);
  assertEquals(body.phone, '+61412345678');
});
