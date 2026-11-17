-- 직접 입력한 책은 만든 사용자만 읽는다. owner_id가 null이면 공용 책
alter table public.books add column owner_id uuid references auth.users on delete cascade;

drop policy "books readable" on public.books;
create policy "books readable" on public.books
  for select to authenticated
  using (owner_id is null or owner_id = (select auth.uid()));
