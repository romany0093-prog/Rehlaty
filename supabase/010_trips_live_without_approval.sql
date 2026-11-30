-- 010: Trips go live without admin approval.
-- An approved company's new trip is 'active' (visible to customers) the moment it's saved. The company itself
-- still needs approval once (validate_trip refuses trips from unapproved companies). The admin keeps moderation:
-- hide a trip, or reject it — a rejected trip goes back to 'pending' (admin review) when the company edits it.
-- Notifications are written by the server (customers/companies can't insert them): the admin hears about each
-- new trip, and customers with confirmed bookings hear when a departure date moves.

create or replace function public.guard_trip()
 returns trigger language plpgsql set search_path to 'public' as $function$
begin
  if public.trusted() then return new; end if;
  if tg_op = 'INSERT' then
    new.status := 'active';
    if new.company_id is distinct from public.my_company() then raise exception 'FORBIDDEN'; end if;
    if not exists (select 1 from companies where id = new.company_id and status = 'approved') then raise exception 'COMPANY_NOT_APPROVED'; end if;
    return new;
  end if;
  if old.status = 'private' then raise exception 'PRIVATE_LOCKED'; end if;
  new.company_id := old.company_id;
  if new.status is distinct from old.status and not (
       (old.status = 'active' and new.status = 'inactive') or
       (old.status = 'inactive' and new.status = 'active') or
       (old.status = 'pending' and new.status = 'active') or
       (old.status = 'rejected' and new.status = 'pending')) then
    new.status := old.status;
  end if;
  return new;
end $function$;

create or replace function public.on_trip_created() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_co jsonb; v_ar text; v_en text;
begin
  if new.status <> 'active' then return new; end if;
  select data into v_co from companies where id = new.company_id;
  v_ar := left(coalesce(new.data->'title'->>'ar', ''), 120);
  v_en := left(coalesce(nullif(new.data->'title'->>'en', ''), new.data->'title'->>'ar', ''), 120);
  perform _notify('admin', 'رحلة جديدة اتنشرت', 'New trip published',
    coalesce(v_co->'name'->>'ar', '') || ' نشرت "' || v_ar || '".',
    coalesce(nullif(v_co->'name'->>'en', ''), v_co->'name'->>'ar', '') || ' published “' || v_en || '”.', '#/admin/trips');
  perform _act(coalesce(v_co->'name'->>'ar', '') || ' نشرت رحلة جديدة', coalesce(nullif(v_co->'name'->>'en', ''), v_co->'name'->>'ar', '') || ' published a new trip');
  return new;
end $$;
drop trigger if exists trip_created_notify on public.trips;
create trigger trip_created_notify after insert on public.trips for each row execute function public.on_trip_created();

create or replace function public.on_departure_moved() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record; v_t jsonb;
begin
  if new.start_date is not distinct from old.start_date then return new; end if;
  select data into v_t from trips where id = new.trip_id;
  for r in select customer_id, ref from bookings where departure_id = new.id and status = 'confirmed' loop
    perform _notify(r.customer_id::text, 'تغيير موعد الرحلة', 'Trip date changed',
      'موعد ' || coalesce(v_t->'title'->>'ar', '') || ' اتغير إلى ' || new.start_date || '. لو الموعد الجديد مش مناسب تقدر تطلب إلغاء.',
      coalesce(nullif(v_t->'title'->>'en', ''), v_t->'title'->>'ar', '') || ' moved to ' || new.start_date || '. You can request cancellation if it doesn’t suit you.', '#/me/booking/' || r.ref);
  end loop;
  return new;
end $$;
drop trigger if exists departure_moved_notify on public.departures;
create trigger departure_moved_notify after update of start_date on public.departures for each row execute function public.on_departure_moved();

revoke all on function public.on_trip_created() from public, anon, authenticated;
revoke all on function public.on_departure_moved() from public, anon, authenticated;

-- trips that were waiting for approval from approved companies go live now
select set_config('rehlaty.trusted', 'on', true);
update public.trips t set status = 'active'
 where t.status = 'pending' and exists (select 1 from public.companies c where c.id = t.company_id and c.status = 'approved');
