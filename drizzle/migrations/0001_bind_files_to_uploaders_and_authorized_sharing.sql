CREATE OR REPLACE FUNCTION public.can_read_shared_file(file_path text, file_owner text)
RETURNS boolean LANGUAGE sql STABLE SECURITY INVOKER SET search_path = public
AS $$
  SELECT
    EXISTS (SELECT 1 FROM public.messages m WHERE m.attachment_path = file_path AND m.user_id::text = file_owner)
    OR EXISTS (SELECT 1 FROM public.profile_posts p WHERE p.image_path = file_path AND p.author_id::text = file_owner)
    OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id::text = file_owner AND (p.avatar_url = file_path OR p.profile_ext->>'avatarUrl' = file_path OR p.profile_ext->>'bannerUrl' = file_path))
    OR EXISTS (SELECT 1 FROM public.documents d WHERE d.file_url = file_path)
    OR EXISTS (SELECT 1 FROM public.media_assets m WHERE m.file_url = file_path)
    OR EXISTS (SELECT 1 FROM public.engineering_records e WHERE e.file_url = file_path)
    OR EXISTS (SELECT 1 FROM public.expenses e WHERE e.receipt_url = file_path)
    OR EXISTS (SELECT 1 FROM public.research_notes r WHERE r.file_url = file_path)
    OR EXISTS (SELECT 1 FROM public.products p WHERE p.image_url = file_path)
    OR EXISTS (SELECT 1 FROM public.company c WHERE c.logo_url = file_path OR c.cover_url = file_path);
$$;
REVOKE ALL ON FUNCTION public.can_read_shared_file(text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_read_shared_file(text, text) TO authenticated;
COMMENT ON FUNCTION public.can_read_shared_file(text, text) IS 'Checks sharing references using the caller''s existing row-level access, never bypassing private conversations or finance permissions.';
CREATE INDEX IF NOT EXISTS messages_attachment_path_idx ON public.messages (attachment_path) WHERE attachment_path IS NOT NULL;
CREATE INDEX IF NOT EXISTS profile_posts_image_path_idx ON public.profile_posts (image_path) WHERE image_path IS NOT NULL;
CREATE INDEX IF NOT EXISTS profiles_avatar_url_idx ON public.profiles (avatar_url) WHERE avatar_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS profiles_ext_avatar_idx ON public.profiles ((profile_ext->>'avatarUrl'));
CREATE INDEX IF NOT EXISTS profiles_ext_banner_idx ON public.profiles ((profile_ext->>'bannerUrl'));
CREATE INDEX IF NOT EXISTS documents_file_url_idx ON public.documents (file_url) WHERE file_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS media_assets_file_url_idx ON public.media_assets (file_url) WHERE file_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS engineering_records_file_url_idx ON public.engineering_records (file_url) WHERE file_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS expenses_receipt_url_idx ON public.expenses (receipt_url) WHERE receipt_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS research_notes_file_url_idx ON public.research_notes (file_url) WHERE file_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS products_image_url_idx ON public.products (image_url) WHERE image_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS company_logo_url_idx ON public.company (logo_url) WHERE logo_url IS NOT NULL;
CREATE INDEX IF NOT EXISTS company_cover_url_idx ON public.company (cover_url) WHERE cover_url IS NOT NULL;
ALTER POLICY "Team can upload files" ON storage.objects TO authenticated WITH CHECK (
  bucket_id = 'files' AND (select public.is_active_member((select auth.uid())))
  AND owner_id = (select auth.uid()::text)
);
ALTER POLICY "Team can read files" ON storage.objects TO authenticated USING (
  bucket_id = 'files' AND (select public.is_active_member((select auth.uid())))
  AND (owner_id = (select auth.uid()::text) OR (select public.has_role((select auth.uid()), 'founder')) OR public.can_read_shared_file(name, owner_id))
);
ALTER POLICY "Team can update files" ON storage.objects TO authenticated USING (
  bucket_id = 'files' AND (select public.is_active_member((select auth.uid())))
  AND (owner_id = (select auth.uid()::text) OR (select public.has_role((select auth.uid()), 'founder')))
) WITH CHECK (
  bucket_id = 'files' AND (select public.is_active_member((select auth.uid())))
  AND (owner_id = (select auth.uid()::text) OR (select public.has_role((select auth.uid()), 'founder')))
);
ALTER POLICY "Team can delete files" ON storage.objects TO authenticated USING (
  bucket_id = 'files' AND (select public.is_active_member((select auth.uid())))
  AND (owner_id = (select auth.uid()::text) OR (select public.has_role((select auth.uid()), 'founder')))
);