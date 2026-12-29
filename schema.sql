create table public.att_points (id uuid primary key default gen_random_uuid(), instructor uuid not null default auth.uid() references public.profiles on delete cascade, course text not null check (length(course) between 1 and 100), hall text not null check (length(hall) between 1 and 60), secret uuid not null default gen_random_uuid(), active boolean not null default true);
create table public.att_logs (client_uuid uuid primary key, point_id uuid not null references public.att_points on delete cascade, student uuid not null references public.profiles on delete cascade, student_name text, device_id text not null, scanned_at timestamptz not null, received_at timestamptz not null default now(), day date not null, temperature numeric check (temperature between 30 and 45), thermal_status text not null default 'not_checked' check (thermal_status in ('not_checked','normal','high')), thermal_source text check (thermal_source in ('manual','terminal')), sync_status text not null default 'synced', unique (point_id, student, day));
alter table public.att_points enable row level security;
alter table public.att_logs enable row level security;
grant select, insert, update on public.att_points to authenticated;
grant select on public.att_logs to authenticated;
create policy own_points on public.att_points for all to authenticated using (private.staff() and (instructor=auth.uid() or private.has_perm('users'))) with check (private.staff() and (instructor=auth.uid() or private.has_perm('users')));
create policy read_logs on public.att_logs for select to authenticated using (private.is_active() and (student=auth.uid() or exists(select 1 from public.att_points p where p.id=point_id)));

create function private.sig(p public.att_points) returns text language sql immutable set search_path='' as $$ select left(encode(sha256(convert_to(p.secret::text||p.id::text,'utf8')),'hex'),24) $$;
create function public.point_sig(pid uuid) returns text language sql stable security definer set search_path='' as $$
  select private.sig(p) from public.att_points p where p.id=pid and private.staff() and (p.instructor=auth.uid() or private.has_perm('users')) $$;

create function public.sync_attendance(records jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare r jsonb; p public.att_points; t timestamptz; out jsonb := '[]'; res text; n int; who text;
begin
  if not private.is_active() then raise exception 'not allowed'; end if;
  if jsonb_typeof(records)<>'array' or jsonb_array_length(records)>50 then raise exception 'bad request'; end if;
  select name into who from public.profiles where id=auth.uid();
  for r in select * from jsonb_array_elements(records) loop
    begin
      select * into p from public.att_points where id=(r->>'point_id')::uuid and active;
      t := (r->>'scanned_at')::timestamptz;
      select count(*) into n from public.att_logs where student=auth.uid() and received_at > now()-interval '1 hour';
      if exists(select 1 from public.att_logs where client_uuid=(r->>'client_uuid')::uuid and student=auth.uid()) then res := 'ok';
      elsif p.id is null or private.sig(p) is distinct from r->>'sig' then res := 'invalid_qr';
      elsif t is null or t > now()+interval '5 minutes' or t < now()-interval '48 hours' then res := 'bad_time';
      elsif n >= 30 then res := 'rate_limited';
      elsif exists(select 1 from public.att_logs where point_id=p.id and day=(t at time zone 'Asia/Baghdad')::date and (student=auth.uid() or device_id=r->>'device_id')) then res := 'duplicate';
      else
        insert into public.att_logs(client_uuid,point_id,student,student_name,device_id,scanned_at,day)
        values ((r->>'client_uuid')::uuid,p.id,auth.uid(),who,left(r->>'device_id',64),t,(t at time zone 'Asia/Baghdad')::date);
        res := 'ok';
      end if;
    exception when others then res := 'error';
    end;
    out := out || jsonb_build_object('client_uuid', r->>'client_uuid', 'result', res);
  end loop;
  return out;
end $$;

create function public.set_thermal(log uuid, temp numeric, source text) returns boolean language plpgsql security definer set search_path='' as $$
begin
  if not private.staff() then raise exception 'not allowed'; end if;
  update public.att_logs l set temperature=temp, thermal_status=case when temp>=37.5 then 'high' else 'normal' end, thermal_source=source
  where l.client_uuid=log and exists(select 1 from public.att_points p where p.id=l.point_id and (p.instructor=auth.uid() or private.has_perm('users')));
  return found;
end $$;
revoke execute on function public.point_sig(uuid), public.sync_attendance(jsonb), public.set_thermal(uuid,numeric,text) from public, anon;
grant execute on function public.point_sig(uuid), public.sync_attendance(jsonb), public.set_thermal(uuid,numeric,text) to authenticated;
