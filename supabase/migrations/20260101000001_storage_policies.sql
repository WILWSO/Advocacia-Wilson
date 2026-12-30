-- Políticas de storage.objects para os buckets definidos em supabase/config.toml
-- (foto_perfil, documentos_cliente, documentos_processo).
-- Mesma regra de database/storage-buckets-setup.sql.

-- foto_perfil: pública para leitura; cada usuário gerencia a pasta {usuario_id}/
create policy "Usuarios pueden subir sus fotos de perfil"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'foto_perfil' and
  auth.uid()::text = (storage.foldername(name))[1]
);

create policy "Fotos de perfil son públicas"
on storage.objects for select
to public
using (bucket_id = 'foto_perfil');

create policy "Usuarios pueden actualizar sus fotos de perfil"
on storage.objects for update
to authenticated
using (
  bucket_id = 'foto_perfil' and
  auth.uid()::text = (storage.foldername(name))[1]
);

create policy "Usuarios pueden eliminar sus fotos de perfil"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'foto_perfil' and (
    auth.uid()::text = (storage.foldername(name))[1]
    or exists (select 1 from public.usuarios where id = auth.uid() and role = 'admin')
  )
);

-- documentos_cliente (privado)
create policy "Usuarios autenticados pueden subir documentos de clientes"
on storage.objects for insert
to authenticated
with check (bucket_id = 'documentos_cliente');

create policy "Usuarios pueden leer documentos de clientes"
on storage.objects for select
to authenticated
using (
  bucket_id = 'documentos_cliente' and (
    auth.uid()::text = (storage.foldername(name))[1]
    or exists (select 1 from public.usuarios where id = auth.uid() and role in ('admin', 'advogado'))
  )
);

create policy "Usuarios pueden eliminar documentos de clientes"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'documentos_cliente' and (
    auth.uid()::text = (storage.foldername(name))[1]
    or exists (select 1 from public.usuarios where id = auth.uid() and role = 'admin')
  )
);

-- documentos_processo (privado)
create policy "Usuarios autenticados pueden subir documentos de processos"
on storage.objects for insert
to authenticated
with check (bucket_id = 'documentos_processo');

create policy "Usuarios pueden leer documentos de processos"
on storage.objects for select
to authenticated
using (
  bucket_id = 'documentos_processo' and
  exists (select 1 from public.usuarios where id = auth.uid() and role in ('admin', 'advogado', 'usuario'))
);

create policy "Admin y advogados pueden eliminar documentos de processos"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'documentos_processo' and
  exists (select 1 from public.usuarios where id = auth.uid() and role in ('admin', 'advogado'))
);
