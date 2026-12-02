-- 직접 입력한 책을 서재에서 지우면 books 행도 지운다. 공용 책(owner_id null)은 건드리지 않는다.
-- after delete라 user_books 행은 이미 없고, reading_sessions는 user_books 외래 키로 먼저 지워진다.
create function public.delete_manual_book() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  delete from public.books where isbn = old.isbn and owner_id = old.user_id;
  return null;
end;
$$;

create trigger delete_manual_book
  after delete on public.user_books
  for each row execute function public.delete_manual_book();
