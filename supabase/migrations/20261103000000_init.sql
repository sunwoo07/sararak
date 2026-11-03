-- 사라락 초기 스키마

-- 음원 (음악·환경음). 원본 수치(librosa)와 무드 태그(사람 검수)를 분리 저장.
create table public.tracks (
  id           uuid primary key default gen_random_uuid(),
  kind         text not null check (kind in ('music', 'ambient')),
  title        text not null,
  artist       text,
  storage_path text not null unique,          -- Storage 'tracks' 버킷 내 경로
  license      text not null check (license in ('CC0', 'CC BY')),  -- NC 금지
  source_url   text,
  tempo        real,                           -- librosa 원본 수치
  energy       real,
  brightness   real,
  moods        text[] not null default '{}',   -- 검수된 무드 태그
  created_at   timestamptz not null default now()
);

-- 도서 캐시 (알라딘 결과). Edge Function(service role)만 쓰기.
create table public.books (
  isbn       text primary key,
  title      text not null,
  author     text,
  cover_url  text,
  category   text,                             -- 알라딘 카테고리 원문
  genre      text,                             -- 판별된 장르 (없으면 사용자 선택)
  created_at timestamptz not null default now()
);

-- 내 서재 + 완독 리뷰
create table public.user_books (
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  isbn        text not null references public.books,
  genre       text,                            -- 알라딘에 없을 때 사용자가 고른 장르
  rating      smallint check (rating between 1 and 5),
  review      text,
  finished_at timestamptz,
  created_at  timestamptz not null default now(),
  primary key (user_id, isbn)
);

-- 독서 세션. 시간은 started_at/ended_at 차이로 계산.
create table public.reading_sessions (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  isbn        text not null,
  started_at  timestamptz not null default now(),
  ended_at    timestamptz,
  pages_read  int check (pages_read >= 0),
  weather     text,                            -- null = 위치 거부/조회 실패
  time_of_day text,
  moods       text[] not null default '{}',
  music_id    uuid references public.tracks on delete set null,
  ambient_id  uuid references public.tracks on delete set null,
  sound_rating smallint check (sound_rating between 1 and 5),  -- 원탭 평가 (건너뛰기 = null)
  foreign key (user_id, isbn) references public.user_books on delete cascade
);
create index on public.reading_sessions (user_id, started_at desc);

-- RLS
alter table public.tracks enable row level security;
alter table public.books enable row level security;
alter table public.user_books enable row level security;
alter table public.reading_sessions enable row level security;

create policy "tracks readable" on public.tracks for select to authenticated using (true);
create policy "books readable"  on public.books  for select to authenticated using (true);

create policy "own user_books" on public.user_books for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
create policy "own sessions" on public.reading_sessions for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- 음원 버킷 (공개 읽기, 업로드는 대시보드/service role)
insert into storage.buckets (id, name, public) values ('tracks', 'tracks', true)
on conflict (id) do nothing;
