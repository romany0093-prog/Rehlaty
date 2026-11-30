-- 009: trip logistics (meeting point / flight), child prices, booking tickets (QR verification), trip reminders.
--
-- trips.data.meet          = { mode: 'bus'|'flight'|'self', point: {name,address,lat,lng}, airport: {code,name,terminal,lat,lng} }
-- trips.data.childBands    = [ {from:int, to:int, price:EGP}, ... ]   up to 5 bands, ages 0..17, no overlap
-- trips.data.ticketNotes   = { ar, en }   notes printed on the back of the ticket
-- trips.data.itinerary[i].place = { name, lat, lng }   (optional, drawn on the route map)
-- departures.data          = { meetAt: 'YYYY-MM-DDTHH:MM' (Cairo), flightAt, flightNo }   bus: meetAt; flight: flightAt + meetAt (airport arrival, >= 3h before)
-- bookings.data.lines      = [ {name, age, kind:'adult'|'child', band:'2-5', price} ]   price per traveller after child bands
-- bookings.data.ticketToken= random token printed in the ticket QR; verify_ticket(ref, token) proves the booking is real

-- ---------- helpers ----------
create or replace function public._num_ok(v jsonb, lo numeric, hi numeric) returns boolean language sql immutable as $$
  select v is null or jsonb_typeof(v) = 'null' or (jsonb_typeof(v) = 'number' and (v #>> '{}')::numeric between lo and hi)
$$;
create or replace function public._txt_ok(v jsonb, maxlen int) returns boolean language sql immutable as $$
  select v is null or jsonb_typeof(v) = 'null' or (jsonb_typeof(v) = 'string' and length(v #>> '{}') <= maxlen and (v #>> '{}') !~ '[<>]')
$$;
create or replace function public._place_ok(p jsonb) returns boolean language sql immutable as $$
  select p is null or jsonb_typeof(p) = 'null' or (jsonb_typeof(p) = 'object'
    and public._txt_ok(p->'name', 160) and public._txt_ok(p->'address', 240)
    and public._num_ok(p->'lat', -90, 90) and public._num_ok(p->'lng', -180, 180))
$$;

/** price of one traveller: the company's child band for that age (never above the adult price), else the adult price */
create or replace function public._traveller_price(p_trip jsonb, p_age text, p_adult numeric) returns numeric language plpgsql immutable as $$
declare b jsonb; a int;
begin
  if coalesce(p_age, '') !~ '^[0-9]{1,3}$' then return p_adult; end if;
  a := p_age::int;
  for b in select * from jsonb_array_elements(case when jsonb_typeof(p_trip->'childBands') = 'array' then p_trip->'childBands' else '[]' end) loop
    if a between (b->>'from')::int and (b->>'to')::int then return least(p_adult, greatest(0, (b->>'price')::numeric)); end if;
  end loop;
  return p_adult;
end $$;
create or replace function public._traveller_band(p_trip jsonb, p_age text) returns text language plpgsql immutable as $$
declare b jsonb; a int;
begin
  if coalesce(p_age, '') !~ '^[0-9]{1,3}$' then return null; end if;
  a := p_age::int;
  for b in select * from jsonb_array_elements(case when jsonb_typeof(p_trip->'childBands') = 'array' then p_trip->'childBands' else '[]' end) loop
    if a between (b->>'from')::int and (b->>'to')::int then return (b->>'from') || '-' || (b->>'to'); end if;
  end loop;
  return null;
end $$;

-- ---------- validation ----------
create or replace function public._check_trip_extras(d jsonb) returns void language plpgsql immutable as $$
declare b jsonb; prev int := -1; it jsonb;
begin
  if d ? 'meet' and jsonb_typeof(d->'meet') <> 'null' then
    if jsonb_typeof(d->'meet') <> 'object' or coalesce(d->'meet'->>'mode', 'bus') not in ('bus', 'flight', 'self') then raise exception 'BAD_MEET'; end if;
    if not public._place_ok(d->'meet'->'point') then raise exception 'BAD_MEET'; end if;
    if d->'meet' ? 'airport' and jsonb_typeof(d->'meet'->'airport') = 'object' then
      if not (public._place_ok(d->'meet'->'airport') and public._txt_ok(d->'meet'->'airport'->'terminal', 40)
              and coalesce(d->'meet'->'airport'->>'code', '') ~ '^[A-Z]{0,4}$') then raise exception 'BAD_MEET'; end if;
    end if;
  end if;
  if d ? 'childBands' and jsonb_typeof(d->'childBands') <> 'null' then
    if jsonb_typeof(d->'childBands') <> 'array' or jsonb_array_length(d->'childBands') > 5 then raise exception 'BAD_CHILD_BANDS'; end if;
    for b in select * from jsonb_array_elements(d->'childBands') order by (value->>'from')::int loop
      if coalesce(b->>'from', 'x') !~ '^[0-9]{1,2}$' or coalesce(b->>'to', 'x') !~ '^[0-9]{1,2}$' or jsonb_typeof(b->'price') <> 'number'
         or (b->>'from')::int > (b->>'to')::int or (b->>'to')::int > 17 or (b->>'price')::numeric not between 0 and 1000000
         or (b->>'from')::int <= prev then raise exception 'BAD_CHILD_BANDS'; end if;
      prev := (b->>'to')::int;
    end loop;
  end if;
  if d ? 'ticketNotes' and not (public._txt_ok(d->'ticketNotes'->'ar', 800) and public._txt_ok(d->'ticketNotes'->'en', 800)) then raise exception 'TOO_LONG'; end if;
  for it in select * from jsonb_array_elements(case when jsonb_typeof(d->'itinerary') = 'array' then d->'itinerary' else '[]' end) loop
    if not public._place_ok(it->'place') then raise exception 'BAD_PLACE'; end if;
  end loop;
end $$;

create or replace function public.validate_trip()
 returns trigger language plpgsql set search_path to 'public' as $function$
declare i text; v_co text;
begin
  if tg_op = 'INSERT' and not public._safe_id(new.id) then raise exception 'BAD_ID'; end if;
  for i in select jsonb_array_elements_text(case when jsonb_typeof(new.data->'images') = 'array' then new.data->'images' else '[]' end) loop
    if not public._safe_img(i) then raise exception 'BAD_IMAGE'; end if;
  end loop;
  if coalesce(new.data->>'destId', 'x') !~ '^[A-Za-z0-9_-]{1,64}$' or coalesce(new.data->>'catId', 'x') !~ '^[A-Za-z0-9_-]{1,64}$' then raise exception 'BAD_ID'; end if;
  if length(coalesce(new.data->'title'->>'ar', '')) > 200 or length(coalesce(new.data->'title'->>'en', '')) > 200 then raise exception 'TOO_LONG'; end if;
  if pg_column_size(new.data) > 8000000 then raise exception 'TOO_LARGE'; end if;
  perform public._check_trip_extras(new.data);
  if not public.trusted() then
    select status into v_co from companies where id = coalesce(new.company_id, old.company_id);
    if v_co is distinct from 'approved' then raise exception 'COMPANY_NOT_APPROVED'; end if;
  end if;
  return new;
end $function$;

create or replace function public.validate_departure()
 returns trigger language plpgsql set search_path to 'public' as $function$
declare v_co text; v_meet text := new.data->>'meetAt'; v_fl text := new.data->>'flightAt';
begin
  if tg_op = 'INSERT' and not public._safe_id(new.id) then raise exception 'BAD_ID'; end if;
  if coalesce(v_meet, '') !~ '^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2})?$' or coalesce(v_fl, '') !~ '^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2})?$'
     or coalesce(new.data->>'flightNo', '') !~ '^[A-Za-z0-9 ]{0,12}$' then raise exception 'BAD_TIME'; end if;
  if coalesce(v_fl, '') <> '' and (coalesce(v_meet, '') = '' or v_meet::timestamp > v_fl::timestamp - interval '3 hours') then raise exception 'AIRPORT_3H'; end if;
  if not public.trusted() then
    select status into v_co from companies where id = (select company_id from trips where id = new.trip_id);
    if v_co is distinct from 'approved' then raise exception 'COMPANY_NOT_APPROVED'; end if;
    if tg_op = 'UPDATE' and (new.start_date, new.end_date) is distinct from (old.start_date, old.end_date) and new.start_date <= current_date then raise exception 'DATE_IN_PAST'; end if;
  end if;
  return new;
end $function$;

-- ---------- booking: price per traveller (child bands) + ticket token ----------
create or replace function public._create_booking_core(p_dep text, p_travelers jsonb, p_code text default null)
 returns jsonb language plpgsql security definer set search_path to 'public' as $function$
declare
  v_uid uuid := auth.uid();
  v_prof profiles; v_dep departures; v_trip trips; v_comp companies; v_set jsonb;
  v_n int := jsonb_array_length(p_travelers);
  v_booked int; v_held int; v_sub numeric := 0; v_disc numeric := 0; v_cdisc numeric := 0; v_total numeric; v_rate numeric;
  v_offer jsonb; v_camp jsonb; v_dup bookings; v_b bookings; v_promo text := ''; v_campaign text := null;
  v_t jsonb; v_lines jsonb := '[]'; v_p numeric; v_band text;
begin
  perform set_config('rehlaty.trusted', 'on', true);
  select * into v_prof from profiles where id = v_uid;
  if v_prof.id is null or v_prof.role <> 'customer' then raise exception 'AUTH'; end if;
  if v_prof.status <> 'active' then raise exception 'SUSPENDED'; end if;
  if v_n < 1 or v_n > 40 then raise exception 'COUNT'; end if;
  select * into v_dep from departures where id = p_dep for update;
  if v_dep.id is null then raise exception 'UNAVAILABLE'; end if;
  select * into v_trip from trips where id = v_dep.trip_id;
  select * into v_comp from companies where id = v_trip.company_id;
  if not (v_trip.status = 'active' or (v_trip.status = 'private' and v_trip.data->>'requestCustomer' = v_uid::text)) or v_comp.status <> 'approved' then raise exception 'UNAVAILABLE'; end if;
  if v_trip.status = 'active' and v_n > 10 then raise exception 'COUNT'; end if;
  if v_dep.status <> 'open' or v_dep.start_date <= current_date then raise exception 'DEP_CLOSED'; end if;
  select * into v_dup from bookings where customer_id = v_uid and departure_id = v_dep.id
    and (status = 'confirmed' or (status = 'pending_payment' and hold_until > now())) limit 1;
  if v_dup.id is not null then raise exception 'DUPLICATE:%', v_dup.ref; end if;
  select coalesce(sum(count) filter (where status in ('confirmed','completed','refund_pending')), 0),
         coalesce(sum(count) filter (where status = 'pending_payment' and hold_until > now()), 0)
    into v_booked, v_held from bookings where departure_id = v_dep.id;
  if v_dep.seats - v_booked - v_held < v_n then raise exception 'NO_SEATS:%', greatest(0, v_dep.seats - v_booked - v_held); end if;

  -- price each traveller: child bands set by the company, never above the adult price
  for v_t in select * from jsonb_array_elements(p_travelers) loop
    v_p := public._traveller_price(v_trip.data, v_t->>'age', v_dep.price);
    v_band := public._traveller_band(v_trip.data, v_t->>'age');
    v_sub := v_sub + v_p;
    v_lines := v_lines || jsonb_build_array(jsonb_build_object('name', v_t->>'name', 'age', v_t->>'age', 'kind', case when v_band is null then 'adult' else 'child' end, 'band', v_band, 'price', v_p));
  end loop;

  select data into v_set from settings where id = 'main';
  if coalesce(trim(p_code), '') <> '' then
    select o into v_offer from jsonb_array_elements(coalesce(v_set->'offers', '[]')) o
      where (o->>'active')::boolean and upper(o->>'code') = upper(trim(p_code)) and (o->>'until')::date >= current_date
        and (jsonb_array_length(o->'dests') = 0 or (o->'dests') ? (v_trip.data->>'destId')) limit 1;
    if v_offer is not null then v_disc := round(v_sub * (v_offer->>'percent')::numeric / 100); end if;
  end if;
  select c into v_camp from jsonb_array_elements(coalesce(v_set->'campaigns', '[]')) c
    where (c->>'active')::boolean and current_date between (c->>'from')::date and (c->>'until')::date
      and c->>'companyId' = v_comp.id and (c->'tripIds') ? v_trip.id
    order by (c->>'percent')::numeric desc limit 1;
  if v_camp is not null then v_cdisc := round(v_sub * (v_camp->>'percent')::numeric / 100); end if;
  if v_cdisc >= v_disc and v_cdisc > 0 then
    v_disc := v_cdisc; v_promo := coalesce(v_camp->'title'->>'ar', ''); v_campaign := v_camp->>'id';
  elsif v_disc > 0 then
    v_promo := v_offer->>'code';
  end if;
  v_total := v_sub - v_disc;
  v_rate := coalesce(v_comp.commission, (v_set->>'commission')::numeric, 10);
  insert into bookings (id, ref, customer_id, company_id, trip_id, departure_id, count, status, payment_status, total, commission, commission_rate, hold_until, data)
  values ('b_' || substr(md5(random()::text || clock_timestamp()::text), 1, 12),
          'RH-' || to_char(v_dep.start_date, 'YYMM') || '-' || nextval('booking_ref_seq'),
          v_uid, v_comp.id, v_trip.id, v_dep.id, v_n, 'pending_payment', 'pending', v_total, round(v_total * v_rate / 100), v_rate,
          now() + make_interval(mins => coalesce((v_set->>'holdMinutes')::int, 15)),
          jsonb_build_object('travelers', p_travelers, 'lines', v_lines, 'unitPrice', v_dep.price, 'subtotal', v_sub, 'discount', v_disc, 'promo', v_promo, 'campaignId', v_campaign,
                             'requestId', v_trip.data->>'requestId', 'ticketToken', encode(extensions.gen_random_bytes(9), 'hex')))
  returning * into v_b;
  return to_jsonb(v_b);
end $function$;

-- tokens for bookings made before this migration
update public.bookings set data = data || jsonb_build_object('ticketToken', encode(extensions.gen_random_bytes(9), 'hex')) where not (data ? 'ticketToken');

-- ---------- public ticket check (QR) ----------
-- Needs ref + the secret token printed in the QR, so bookings can't be enumerated. The traveller's name is
-- masked unless the viewer is the booking's company, the customer, or the admin.
create or replace function public.verify_ticket(p_ref text, p_token text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions as $$
declare v_b bookings; v_t trips; v_d departures; v_c companies; v_full boolean; v_lead text; v_me profiles;
begin
  if not public._throttle('verify_ip:' || public._client_ip(), 60, interval '10 minutes', interval '10 minutes') then raise exception 'RATE_LIMIT'; end if;
  select * into v_b from bookings where ref = upper(trim(coalesce(p_ref, '')));
  if v_b.id is null or coalesce(v_b.data->>'ticketToken', '') = '' or v_b.data->>'ticketToken' <> coalesce(p_token, '') then
    return jsonb_build_object('valid', false);
  end if;
  select * into v_t from trips where id = v_b.trip_id;
  select * into v_d from departures where id = v_b.departure_id;
  select * into v_c from companies where id = v_b.company_id;
  select * into v_me from profiles where id = auth.uid();
  v_full := v_me.id is not null and (v_me.role = 'admin' or v_me.id = v_b.customer_id or (v_me.role = 'company' and v_me.company_id = v_b.company_id));
  v_lead := coalesce(v_b.data->'travelers'->0->>'name', '');
  if not v_full then v_lead := split_part(v_lead, ' ', 1) || case when position(' ' in v_lead) > 0 then ' ' || left(split_part(v_lead, ' ', 2), 1) || '.' else '' end; end if;
  return jsonb_build_object('valid', v_b.status in ('confirmed', 'completed') and v_b.payment_status in ('paid', 'partially_refunded'),
    'status', v_b.status, 'paymentStatus', v_b.payment_status, 'ref', v_b.ref, 'count', v_b.count, 'lead', v_lead, 'full', v_full,
    'trip', v_t.data->'title', 'company', v_c.data->'name', 'start', v_d.start_date, 'end', v_d.end_date,
    'travelers', case when v_full then v_b.data->'lines' else null end);
end $$;
revoke all on function public.verify_ticket(text, text) from public;
grant execute on function public.verify_ticket(text, text) to anon, authenticated;

-- ---------- reminders: the day before (from 18:00 Cairo) and on the day (by 07:00, or 2 h before meeting if earlier) ----------
create or replace function public.send_trip_reminders() returns int
language plpgsql security definer set search_path = public as $$
declare r record; v_now timestamp := (now() at time zone 'Africa/Cairo'); v_n int := 0; v_when text; v_where text; v_ar text; v_en text; v_meet timestamp; v_fl timestamp; v_mode text;
begin
  perform set_config('rehlaty.trusted', 'on', true);
  for r in
    select b.id, b.ref, b.customer_id, b.data bd, d.start_date, d.data dd, t.data td
      from bookings b join departures d on d.id = b.departure_id join trips t on t.id = b.trip_id
     where b.status = 'confirmed' and d.start_date between v_now::date and v_now::date + 1
  loop
    v_mode := coalesce(r.td->'meet'->>'mode', 'bus');
    v_meet := nullif(r.dd->>'meetAt', '')::timestamp; v_fl := nullif(r.dd->>'flightAt', '')::timestamp;
    v_when := coalesce(to_char(v_meet, 'HH24:MI'), '');
    v_where := case when v_mode = 'flight' then coalesce(r.td->'meet'->'airport'->>'name', '') || coalesce(' – صالة ' || nullif(r.td->'meet'->'airport'->>'terminal', ''), '')
                    else coalesce(r.td->'meet'->'point'->>'name', '') end;
    if v_mode = 'flight' and v_fl is not null then
      v_ar := 'طيارتك ' || coalesce(nullif(r.dd->>'flightNo', '') || ' ', '') || 'الساعة ' || to_char(v_fl, 'HH24:MI') || ' من ' || v_where || '. لازم توصل المطار قبل الساعة ' || v_when || '.';
      v_en := 'Your flight ' || coalesce(nullif(r.dd->>'flightNo', '') || ' ', '') || 'leaves at ' || to_char(v_fl, 'HH24:MI') || '. Be at the airport by ' || v_when || '.';
    elsif v_when <> '' then
      v_ar := 'التجمع الساعة ' || v_when || coalesce(' في ' || nullif(v_where, ''), '') || '. اوصل قبلها بربع ساعة ومعاك التذكرة.';
      v_en := 'Meeting at ' || v_when || coalesce(' – ' || nullif(v_where, ''), '') || '. Arrive 15 minutes early with your ticket.';
    else
      v_ar := 'افتح الحجز علشان تشوف تفاصيل التجمع والتذكرة.'; v_en := 'Open your booking for the meeting details and ticket.';
    end if;
    if r.start_date = v_now::date + 1 and v_now::time >= time '18:00' and not (r.bd ? 'rem1') then
      perform _notify(r.customer_id::text, 'تذكير: رحلتك بكرة – ' || (r.td->'title'->>'ar'), 'Reminder: your trip is tomorrow', v_ar, v_en, '#/me/booking/' || r.ref);
      update bookings set data = data || '{"rem1": true}' where id = r.id; v_n := v_n + 1;
    elsif r.start_date = v_now::date and not (r.bd ? 'rem0')
          and v_now >= least(r.start_date + time '07:00', coalesce(v_meet - interval '2 hours', r.start_date + time '07:00')) then
      perform _notify(r.customer_id::text, 'النهارده رحلتك – ' || (r.td->'title'->>'ar'), 'Your trip is today', v_ar, v_en, '#/me/booking/' || r.ref);
      update bookings set data = data || '{"rem0": true}' where id = r.id; v_n := v_n + 1;
    end if;
  end loop;
  return v_n;
end $$;
revoke all on function public.send_trip_reminders() from public, anon, authenticated;

-- hourly reminder job (pg_cron)
create extension if not exists pg_cron;
select cron.schedule('utravel-trip-reminders', '7 * * * *', $cron$select public.send_trip_reminders()$cron$);
