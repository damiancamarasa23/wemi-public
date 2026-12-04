-- 05: Foto de perfil (se carga después del registro).
-- La imagen vive en Supabase Storage, en un espacio PRIVADO: cada persona solo accede a su carpeta.
-- En la tabla usuarios se guarda únicamente la ruta del archivo. Se puede correr más de una vez.

alter table public.usuarios add column if not exists foto_path text;

-- Guarda (o quita, con null) la ruta de la foto. Tiene que estar dentro de la carpeta de la persona.
create or replace function public.guardar_foto(p_path text)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then raise exception 'No autenticado'; end if;
  if not exists (select 1 from public.usuarios where id = auth.uid()) then
    raise exception 'Usuario sin registro completo';
  end if;
  if p_path is not null and (
       length(p_path) > 200
       or split_part(p_path, '/', 1) <> auth.uid()::text
       or p_path !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]+$'
     ) then
    raise exception 'Ruta de foto inválida';
  end if;
  update public.usuarios set foto_path = p_path where id = auth.uid();
end $$;

revoke all on function public.guardar_foto(text) from public, anon;
grant execute on function public.guardar_foto(text) to authenticated;

-- Espacio de almacenamiento privado: máx. 2 MB, solo imágenes.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', false, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = false, file_size_limit = 2097152, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

-- Cada persona solo puede ver, subir, reemplazar y borrar archivos de SU carpeta (carpeta = su id).
drop policy if exists fotos_ver_propia on storage.objects;
create policy fotos_ver_propia on storage.objects for select to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_subir_propia on storage.objects;
create policy fotos_subir_propia on storage.objects for insert to authenticated
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_reemplazar_propia on storage.objects;
create policy fotos_reemplazar_propia on storage.objects for update to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists fotos_borrar_propia on storage.objects;
create policy fotos_borrar_propia on storage.objects for delete to authenticated
  using (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);
