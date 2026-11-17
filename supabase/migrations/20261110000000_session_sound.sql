-- 세션 소리 기록, 페이지 범위, 일시정지, 날씨 캐시

alter table public.books add column pages int check (pages > 0);
alter table public.books add column link text;  -- YES24 상품 상세 (출처 연결 의무)
alter table public.tracks add column cover_url text;
alter table public.user_books add column current_page int not null default 0 check (current_page >= 0);

alter table public.reading_sessions
  drop column sound_rating,
  drop column music_id,
  drop column pages_read,
  add column liked       boolean,                       -- null = 평가 안 함
  add column start_page  int check (start_page >= 0),
  add column end_page    int check (end_page >= 0),
  add column paused_ms   bigint not null default 0,      -- 지금까지 멈춘 시간 합
  add column paused_at   timestamptz,                    -- 멈춘 상태면 멈춘 시각
  add column ambient_key text,
  add constraint reading_sessions_weather_check
    check (weather in ('clear', 'cloudy', 'rain', 'snow')),
  add constraint reading_sessions_time_of_day_check
    check (time_of_day in ('morning', 'day', 'evening', 'night'));

-- 세션 중 재생된 곡 순서 (다시 듣기용)
create table public.session_tracks (
  session_id uuid not null references public.reading_sessions on delete cascade,
  position   int not null,
  track_id   uuid references public.tracks on delete set null,
  played_at  timestamptz not null default now(),
  primary key (session_id, position)
);
alter table public.session_tracks enable row level security;
create policy "own session_tracks" on public.session_tracks for all to authenticated
  using (exists (select 1 from public.reading_sessions s
                 where s.id = session_id and s.user_id = (select auth.uid())))
  with check (exists (select 1 from public.reading_sessions s
                      where s.id = session_id and s.user_id = (select auth.uid())));

-- 날씨 캐시 (약 10km 칸). Edge Function(service role)만 읽고 쓴다.
create table public.weather_cache (
  cell       text primary key,
  weather    text not null check (weather in ('clear', 'cloudy', 'rain', 'snow')),
  fetched_at timestamptz not null
);
alter table public.weather_cache enable row level security;
