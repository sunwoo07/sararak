-- 사용자별 하루 호출 한도를 종류(kind)별로 센다. book_quota(YES24 전용)를 대신한다.
-- yes24: 검색과 ISBN 조회, manual: 직접 입력한 책 생성, weather: OpenWeather 캐시 미스. 한도 수치는 _shared/quota.ts.
-- RLS를 켜고 정책을 두지 않아 service role(Edge Function)만 읽고 쓴다.
create table public.api_quota (
  user_id uuid references auth.users on delete cascade,
  day date,
  kind text check (kind in ('yes24', 'manual', 'weather')),
  count int not null default 0,
  primary key (user_id, day, kind)
);
alter table public.api_quota enable row level security;

-- 한국 날짜 기준으로 1 올리고 올린 값을 돌려준다
create function public.bump_quota(uid uuid, kind text) returns int
language sql set search_path = ''
as $$
  insert into public.api_quota as q (user_id, day, kind, count)
  values (uid, (now() at time zone 'Asia/Seoul')::date, kind, 1)
  on conflict (user_id, day, kind) do update set count = q.count + 1
  returning q.count;
$$;
-- public 스키마 함수는 기본으로 누구나 rpc로 부를 수 있어 service role만 남긴다
revoke execute on function public.bump_quota(uuid, text) from public, anon, authenticated;
grant execute on function public.bump_quota(uuid, text) to service_role;

drop function public.bump_book_quota(uuid);
drop table public.book_quota;
