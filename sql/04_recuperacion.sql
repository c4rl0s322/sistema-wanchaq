BEGIN;
CREATE OR REPLACE FUNCTION public.wanchaq_solicitar_clave(p_email text,p_celular text)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE v_id uuid; v_nombre text;
BEGIN
 SELECT p.id, trim(p.nombre || ' ' || p.apellidos)
 INTO v_id,v_nombre
 FROM public.perfiles p JOIN auth.users u ON u.id=p.id
 WHERE p.rol='colaborador' AND p.activo AND NOT p.pendiente
 AND lower(trim(u.email))=lower(trim(p_email))
 AND (coalesce(trim(p.celular),'')='' OR
 regexp_replace(regexp_replace(p.celular,'[^0-9]','','g'),'^51(?=9[0-9]{8}$)','')=p_celular)
 LIMIT 1;
 IF v_id IS NOT NULL THEN
 INSERT INTO public.solicitudes_clave(usuario_id,nombre) VALUES(v_id,v_nombre)
 ON CONFLICT (usuario_id) WHERE estado='pendiente' DO NOTHING;
 END IF;
 RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.wanchaq_solicitar_clave(text,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.wanchaq_solicitar_clave(text,text) TO service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;
