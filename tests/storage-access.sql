-- Read-only catalog regression checks; executable with Lovable Cloud read_query.
-- These assert the deployed policy definitions, not end-to-end file operations.
WITH policies AS (
 SELECT policyname, cmd, roles, qual, with_check FROM pg_policies
 WHERE schemaname = 'storage' AND tablename = 'objects'
), selected AS (
 SELECT * FROM policies WHERE policyname IN
 ('Team can upload files', 'Team can read files', 'Team can update files', 'Team can delete files')
), tests AS (
 SELECT 'only authenticated active members' AS label,
   count(*) = 4 AND bool_and(roles = ARRAY['authenticated']::name[] AND coalesce(qual,with_check) LIKE '%is_active_member%' AND coalesce(qual,with_check) LIKE '%auth.uid()%') AS passed FROM selected
 UNION ALL
 SELECT 'upload must belong to caller', count(*) = 1 AND bool_and(with_check LIKE '%owner_id =%' AND with_check LIKE '%auth.uid()%') FROM selected WHERE cmd = 'INSERT'
 UNION ALL
 SELECT 'replacement checks old and new ownership', count(*) = 1 AND bool_and(qual LIKE '%owner_id =%' AND with_check LIKE '%owner_id =%' AND qual = with_check) FROM selected WHERE cmd = 'UPDATE'
 UNION ALL
 SELECT 'deletion is owner-bound', count(*) = 1 AND bool_and(qual LIKE '%owner_id =%' AND qual LIKE '%auth.uid()%') FROM selected WHERE cmd = 'DELETE'
 UNION ALL
 SELECT 'downloads require ownership or authorized sharing', count(*) = 1 AND bool_and(qual LIKE '%owner_id =%' AND qual LIKE '%can_read_shared_file(name, owner_id)%') FROM selected WHERE cmd = 'SELECT'
 UNION ALL
 SELECT 'founder retains read and management', count(*) = 3 AND bool_and(qual LIKE '%has_role%' AND qual LIKE '%founder%') FROM selected WHERE cmd IN ('SELECT','UPDATE','DELETE')
 UNION ALL
 SELECT 'sharing cannot bypass table access', count(*) = 1 AND bool_and(NOT prosecdef) FROM pg_proc WHERE oid = 'public.can_read_shared_file(text,text)'::regprocedure
 UNION ALL
 SELECT 'private bucket stays private', count(*) = 1 AND bool_and(NOT public) FROM storage.buckets WHERE id = 'files'
 UNION ALL
 SELECT 'no other broad storage policy', count(*) = 0 FROM policies WHERE policyname NOT IN ('Team can upload files','Team can read files','Team can update files','Team can delete files') AND cmd IN ('ALL','SELECT','INSERT','UPDATE','DELETE')
)
SELECT label, passed FROM tests ORDER BY label;
