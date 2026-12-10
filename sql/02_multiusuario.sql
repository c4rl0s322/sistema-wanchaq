BEGIN;
-- No crea registros ni altera los existentes.
CREATE OR REPLACE FUNCTION public.wanchaq_guardar(p_id bigint, p_reg jsonb, p_det jsonb, p_fotos jsonb, p_actor uuid)
RETURNS bigint LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE rid bigint; m text := p_reg->>'modulo'; oldrow jsonb;
BEGIN
 IF NOT EXISTS (SELECT 1 FROM perfiles WHERE id=p_actor AND activo AND rol IN ('administrador','colaborador')) THEN RAISE EXCEPTION 'Acceso no autorizado'; END IF;
 IF p_id IS NULL THEN
 INSERT INTO registros(modulo,categoria,via,referencia,latitud,longitud,precision_gps_metros,usuario_id)
 VALUES(m,p_reg->>'categoria',p_reg->>'via',p_reg->>'referencia',(p_reg->>'latitud')::float8,(p_reg->>'longitud')::float8,(p_reg->>'precision_gps_metros')::float8,p_actor) RETURNING id INTO rid;
 ELSE
 SELECT to_jsonb(r) INTO oldrow FROM registros r WHERE id=p_id AND modulo=m AND (usuario_id=p_actor OR EXISTS (SELECT 1 FROM perfiles WHERE id=p_actor AND activo AND rol='administrador')) FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Registro no encontrado'; END IF;
 rid:=p_id;
 UPDATE registros SET categoria=p_reg->>'categoria',via=p_reg->>'via',referencia=p_reg->>'referencia',latitud=(p_reg->>'latitud')::float8,longitud=(p_reg->>'longitud')::float8,precision_gps_metros=(p_reg->>'precision_gps_metros')::float8,actualizado_en=now() WHERE id=rid;
 END IF;
 IF m='incidencias' THEN
 INSERT INTO incidencias_urbanas(registro_id,descripcion) VALUES(rid,p_det->>'descripcion') ON CONFLICT(registro_id) DO UPDATE SET descripcion=excluded.descripcion;
 ELSIF m='espacios' THEN
 INSERT INTO espacios_publicos(registro_id,descripcion,cerco_perimetrico,nombre_institucion,tipo_gestion,nivel_educativo,cancha_deportiva) VALUES(rid,p_det->>'descripcion',p_det->>'cerco_perimetrico',p_det->>'nombre_institucion',p_det->>'tipo_gestion',p_det->>'nivel_educativo',p_det->>'cancha_deportiva') ON CONFLICT(registro_id) DO UPDATE SET descripcion=excluded.descripcion,cerco_perimetrico=excluded.cerco_perimetrico,nombre_institucion=excluded.nombre_institucion,tipo_gestion=excluded.tipo_gestion,nivel_educativo=excluded.nivel_educativo,cancha_deportiva=excluded.cancha_deportiva;
 ELSIF m='materiales' THEN
 INSERT INTO recojo_materiales(registro_id,material) VALUES(rid,p_det->>'material') ON CONFLICT(registro_id) DO UPDATE SET material=excluded.material;
 ELSE RAISE EXCEPTION 'Modulo no valido'; END IF;
 DELETE FROM fotografias WHERE registro_id=rid;
 INSERT INTO fotografias(registro_id,posicion,archivo,nombre_original,mime,bytes) SELECT rid,f.posicion,f.archivo,f.nombre_original,f.mime,f.bytes FROM jsonb_to_recordset(p_fotos) AS f(posicion int,archivo text,nombre_original text,mime text,bytes int);
 INSERT INTO historial_cambios(registro_id,usuario_id,accion,datos_anteriores,datos_nuevos) VALUES(rid,p_actor,CASE WHEN p_id IS NULL THEN 'crear' ELSE 'editar' END,oldrow,p_reg||p_det);
 RETURN rid;
END; $$;
REVOKE ALL ON FUNCTION public.wanchaq_guardar(bigint,jsonb,jsonb,jsonb,uuid) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.wanchaq_guardar(bigint,jsonb,jsonb,jsonb,uuid) TO service_role;
GRANT USAGE ON SCHEMA public TO service_role;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.registros,public.incidencias_urbanas,public.espacios_publicos,public.recojo_materiales,public.fotografias,public.historial_cambios TO service_role;
GRANT SELECT ON public.perfiles,public.categorias TO service_role;
GRANT INSERT,UPDATE ON public.perfiles TO service_role;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA public TO service_role;
COMMIT;
