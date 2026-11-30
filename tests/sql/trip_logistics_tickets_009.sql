-- Rollback test for supabase/009 (child prices, logistics validation, ticket QR verify, reminders).
-- Runs against the live project's real fixtures (trip t_ypdg0hzgv5, company c_33afbae1a8, customer 79dfaf28-…);
-- adjust those ids for another database. Ends with RAISE so everything is rolled back; read the RESULTS list.
-- Expected: subtotal=1500 discount=75 total=1425, lines adult/child 2-5/child 0-1, verify_valid=true, lead masked,
-- wrong token -> valid:false, overlap/over-17 bands + HTML/lat errors refused, airport 2h refused / 3h accepted,
-- reminders_sent=1 then 0, customers can't run reminders.
create temp table r(k text, v text);
grant all on r to authenticated, anon;
select set_config('rehlaty.trusted','on',true);
update trips set data = data || '{"childBands":[{"from":0,"to":1,"price":0},{"from":2,"to":5,"price":500}],"meet":{"mode":"bus","point":{"name":"ميدان التحرير","address":"أمام المتحف","lat":30.0444,"lng":31.2357}},"ticketNotes":{"ar":"احضر البطاقة","en":""}}'::jsonb where id='t_ypdg0hzgv5';
insert into departures(id, trip_id, company_id, start_date, end_date, price, seats, status, data) values ('d_test009','t_ypdg0hzgv5','c_33afbae1a8', current_date + 5, current_date + 8, 1000, 10, 'open', '{"meetAt":"2026-12-05T06:30"}');
insert into departures(id, trip_id, company_id, start_date, end_date, price, seats, status, data) values ('d_today009','t_ypdg0hzgv5','c_33afbae1a8', current_date, current_date + 2, 1000, 10, 'open', jsonb_build_object('meetAt', to_char(current_date,'YYYY-MM-DD') || 'T23:30'));
select set_config('rehlaty.trusted','',true);
select set_config('request.jwt.claims', '{"sub":"79dfaf28-af45-44a4-9411-a913ed00420d","role":"authenticated"}', true);
set local role authenticated;
do $t$ declare b jsonb; begin
  b := public.create_booking('d_test009', '[{"name":"Romany Maher","age":"30","phone":"01000000000"},{"name":"Kid One","age":"4","phone":""},{"name":"Baby Two","age":"1","phone":""}]'::jsonb, 'WELCOME5');
  insert into r values ('subtotal', b->'data'->>'subtotal'), ('discount', b->'data'->>'discount'), ('total', b->>'total'),
    ('lines', (select string_agg((l->>'kind')||':'||coalesce(l->>'band','-')||':'||(l->>'price'), ' ') from jsonb_array_elements(b->'data'->'lines') l)),
    ('has_token', (length(b->'data'->>'ticketToken') = 18)::text), ('ref', b->>'ref');
end $t$;
reset role;
select set_config('rehlaty.trusted','on',true);
update bookings set status='confirmed', payment_status='paid' where ref = (select v from r where k='ref');
select set_config('rehlaty.trusted','',true);
select set_config('request.jwt.claims', '{"role":"anon"}', true);
set local role anon;
do $t$ declare v jsonb; tok text; begin
  select data->>'ticketToken' into tok from bookings where ref = (select v from r where k='ref');
  insert into r values ('anon_cannot_read_token', coalesce(tok,'NULL'));
end $t$;
reset role;
do $t$ declare v jsonb; tok text; rf text; begin
  select v into rf from r where k='ref'; select data->>'ticketToken' into tok from bookings where ref = rf;
  perform set_config('request.jwt.claims', '{"role":"anon"}', true);
  execute 'set local role anon';
  v := public.verify_ticket(rf, tok);
  insert into r values ('verify_valid', v->>'valid'), ('verify_lead_masked', v->>'lead'), ('verify_no_travellers_for_anon', coalesce(v->>'travelers','NULL'));
  v := public.verify_ticket(rf, 'deadbeefdeadbeefde');
  insert into r values ('verify_wrong_token', v::text);
  execute 'reset role';
end $t$;
-- validation
select set_config('rehlaty.trusted','on',true);
do $t$ begin
  begin update trips set data = data || '{"childBands":[{"from":0,"to":5,"price":0},{"from":3,"to":8,"price":10}]}'::jsonb where id='t_ypdg0hzgv5'; insert into r values ('overlap_bands','accepted'); exception when others then insert into r values ('overlap_bands', sqlerrm); end;
  begin update trips set data = data || '{"childBands":[{"from":0,"to":20,"price":0}]}'::jsonb where id='t_ypdg0hzgv5'; insert into r values ('band_over_17','accepted'); exception when others then insert into r values ('band_over_17', sqlerrm); end;
  begin update trips set data = data || '{"meet":{"mode":"bus","point":{"name":"<script>","lat":30,"lng":31}}}'::jsonb where id='t_ypdg0hzgv5'; insert into r values ('meet_html','accepted'); exception when others then insert into r values ('meet_html', sqlerrm); end;
  begin update trips set data = data || '{"meet":{"mode":"bus","point":{"name":"x","lat":300,"lng":31}}}'::jsonb where id='t_ypdg0hzgv5'; insert into r values ('meet_bad_lat','accepted'); exception when others then insert into r values ('meet_bad_lat', sqlerrm); end;
  begin update departures set data = '{"flightAt":"2026-12-05T10:00","meetAt":"2026-12-05T08:00"}' where id='d_test009'; insert into r values ('airport_2h','accepted'); exception when others then insert into r values ('airport_2h', sqlerrm); end;
  begin update departures set data = '{"flightAt":"2026-12-05T10:00","meetAt":"2026-12-05T07:00","flightNo":"MS 123"}' where id='d_test009'; insert into r values ('airport_3h','accepted'); exception when others then insert into r values ('airport_3h', sqlerrm); end;
  begin update trips set data = jsonb_set(data, '{itinerary,0,place}', '{"name":"رأس محمد","lat":27.73,"lng":34.25}') where id='t_ypdg0hzgv5'; insert into r values ('itin_place','accepted'); exception when others then insert into r values ('itin_place', sqlerrm); end;
end $t$;
-- reminders: a confirmed booking travelling today
insert into bookings (id, ref, customer_id, company_id, trip_id, departure_id, count, status, payment_status, total, commission, commission_rate, data)
values ('b_rem009', 'RH-TEST-9', '79dfaf28-af45-44a4-9411-a913ed00420d', 'c_33afbae1a8', 't_ypdg0hzgv5', 'd_today009', 1, 'confirmed', 'paid', 1000, 100, 10, '{"travelers":[{"name":"Romany Maher","age":"30"}]}');
do $t$ declare n int; m int; begin
  n := public.send_trip_reminders(); m := public.send_trip_reminders();
  insert into r values ('reminders_sent', n::text), ('reminders_again', m::text),
    ('reminder_text', (select left(title::text,60) || ' | ' || left(body::text, 120) from notifications where to_user='79dfaf28-af45-44a4-9411-a913ed00420d' and link='#/me/booking/RH-TEST-9' limit 1));
end $t$;
do $t$ begin
  begin execute 'set local role authenticated'; perform public.send_trip_reminders(); insert into r values ('customer_can_run_reminders','yes'); exception when others then insert into r values ('customer_can_run_reminders', sqlerrm); end;
  execute 'reset role';
end $t$;
do $z$ begin raise exception 'RESULTS: %', (select string_agg(k||'='||v, E'\n') from r); end $z$;
