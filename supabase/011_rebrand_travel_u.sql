-- =====================================================================
-- 011 – Rebrand: UTravel → Travel U in server-generated texts and site content.
-- Internal identifiers (rehlaty.trusted flag, utravel-* cache names, table names) are unchanged.
-- The support e-mail moved to support@travelu.eg (see the update at the end).
-- =====================================================================
do $$
declare f record;
begin
  for f in select p.oid from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosrc like '%UTravel%' loop
    execute replace(pg_get_functiondef(f.oid), 'UTravel', 'Travel U');
  end loop;
end $$;
update public.settings
   set data = replace(data::text, 'UTravel', 'Travel U')::jsonb
 where id = 'main' and data::text like '%UTravel%';
update public.settings
   set data = replace(data::text, 'support@utravel.eg', 'support@travelu.eg')::jsonb
 where id = 'main' and data::text like '%support@utravel.eg%';
