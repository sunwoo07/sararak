-- 사용자별 하루 YES24 호출 수. 공용 한도(하루 20,000회)를 한 사용자가 다 쓰지 못하게 book 함수가 센다.
-- RLS를 켜고 정책을 두지 않아 service role(Edge Function)만 읽고 쓴다.
create table public.book_quota (
  user_id uuid references auth.users on delete cascade,
  day date,
  count int not null default 0,
  primary key (user_id, day)
);
alter table public.book_quota enable row level security;

-- 한국 날짜 기준으로 1 올리고 올린 값을 돌려준다
create function public.bump_book_quota(uid uuid) returns int
language sql set search_path = ''
as $$
  insert into public.book_quota as q (user_id, day, count)
  values (uid, (now() at time zone 'Asia/Seoul')::date, 1)
  on conflict (user_id, day) do update set count = q.count + 1
  returning q.count;
$$;
-- public 스키마 함수는 기본으로 누구나 rpc로 부를 수 있어 service role만 남긴다
revoke execute on function public.bump_book_quota(uuid) from public, anon, authenticated;
grant execute on function public.bump_book_quota(uuid) to service_role;
