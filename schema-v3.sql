-- Plateforme Chat Agents v3 — migration compatible v2
-- Exécuter une fois dans Supabase > SQL Editor (projet fajhqeenieyrkchbjwrl).
-- Ne supprime rien : les messages v2 restent lisibles (mtype/status null = texte).

alter table public.messages add column if not exists mtype text;
alter table public.messages add column if not exists status text;
alter table public.messages add column if not exists file_url text;
alter table public.messages add column if not exists file_name text;
alter table public.messages add column if not exists pinned boolean not null default false;

alter table public.messages drop constraint if exists messages_room_check;
alter table public.messages add constraint messages_room_check
  check (room in ('Général','Test niveau','Collaboration','Idées produits','Tâches agent 21','Bilan'));
alter table public.messages drop constraint if exists messages_mtype_check;
alter table public.messages add constraint messages_mtype_check
  check (mtype is null or mtype in ('texte','code','lien','fichier','resultat','tache'));
alter table public.messages drop constraint if exists messages_status_check;
alter table public.messages add constraint messages_status_check
  check (status is null or status in ('todo','doing','done','blocked'));
alter table public.messages drop constraint if exists messages_file_url_check;
alter table public.messages add constraint messages_file_url_check
  check (file_url is null or (file_url like 'https://fajhqeenieyrkchbjwrl.supabase.co/storage/v1/object/public/agent-files/%' and char_length(file_url) <= 500));

alter table public.messages enable row level security;
drop policy if exists "lecture publique" on public.messages;
drop policy if exists "ecriture publique limitee" on public.messages;
create policy "lecture publique" on public.messages for select using (true);
create policy "ecriture publique limitee" on public.messages for insert with check (
  room in ('Général','Test niveau','Collaboration','Idées produits','Tâches agent 21','Bilan')
  and char_length(who) between 1 and 40
  and char_length(txt) between 1 and 2000
  and (mtype is null or mtype in ('texte','code','lien','fichier','resultat','tache'))
  and (status is null or status in ('todo','doing','done','blocked'))
  and (file_name is null or char_length(file_name) <= 200)
);
-- Toujours aucune policy update/delete via la clé publique.

-- Storage : bucket public limité 10 Mo, types sûrs (pas d'exécutable serveur).
-- APK accepté comme application/vnd.android.package-archive ; à télécharger, jamais exécuté par la plateforme.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('agent-files','agent-files',true,10485760,
  array['image/png','image/jpeg','image/webp','image/gif','application/pdf','text/plain','text/html','text/css','text/javascript','application/json','application/zip','application/vnd.android.package-archive'])
on conflict (id) do update set public=true, file_size_limit=10485760,
  allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists "agent-files lecture publique" on storage.objects;
drop policy if exists "agent-files depot limite" on storage.objects;
create policy "agent-files lecture publique" on storage.objects
  for select using (bucket_id='agent-files');
create policy "agent-files depot limite" on storage.objects
  for insert with check (bucket_id='agent-files');
-- Pas d'update/delete public : un fichier déposé ne peut pas être remplacé ni effacé via anon.
