import assert from 'node:assert/strict';
import worker from '../src/worker.js';
import fs from 'node:fs';
const geo=JSON.parse(fs.readFileSync(new URL('../public/wanchaq.geojson',import.meta.url)));
const env={SUPABASE_URL:'https://mock.supabase.co',SUPABASE_PUBLISHABLE_KEY:'sb_publishable_mock',SUPABASE_SECRET_KEY:'sb_secret_mock',ASSETS:{fetch:async()=>Response.json(geo)}};
const origin='https://wanchaq.example';let uploads=0,write=null;let role="administrador",active=true,lastQuery=null;const uid='11111111-1111-1111-1111-111111111111';
globalThis.fetch=async (u,opts={})=>{const path=new URL(u).pathname;if(path==='/auth/v1/user')return Response.json({id:uid});if(path==='/auth/v1/token')return Response.json({user:{id:uid},access_token:'mock',expires_in:3600});if(path==='/rest/v1/perfiles')return Response.json([{rol:role,activo:active}]);if(path==='/rest/v1/categorias')return Response.json(Array.from({length:14},(_,id)=>({id})));if(path==='/rest/v1/registros'){lastQuery=new URL(u).searchParams;return Response.json([]);}if(path==='/rest/v1/fotografias'){lastQuery=new URL(u).searchParams;return Response.json([]);}if(path.startsWith('/storage/v1/object/fotografias/')){uploads++;return Response.json({ok:true});}if(path==='/rest/v1/rpc/wanchaq_guardar'){write=JSON.parse(opts.body);return Response.json(123);}throw Error('Unexpected '+path);};
const request=(p,opts={})=>worker.fetch(new Request(origin+p,opts),env);const headers={Cookie:'wanchaq_session=mock',Origin:origin,'Content-Type':'application/json'};
assert.equal((await request('/')).status,303);assert.equal((await request('/incidencias/api/reportes')).status,401);assert.equal((await (await request('/health')).json()).categorias,14);assert.equal((await request('/incidencias/api/reportes',{headers})).status,200);assert.equal((await request('/incidencias/api/reportes',{method:'POST',headers:{...headers,Origin:'https://bad.example'},body:'{}'})).status,403);
// Use a point verified inside the polygon with a separate ray test.
const ring=geo.features[0].geometry.coordinates[0];const xs=ring.map(x=>x[0]),ys=ring.map(x=>x[1]);function inside(x,y){let v=false;for(let i=0,j=ring.length-1;i<ring.length;j=i++){const [a,b]=ring[i],[c,d]=ring[j];if((b>y)!==(d>y)&&x<(c-a)*(y-b)/(d-b)+a)v=!v;}return v;}
let point;for(let i=1;i<20&&!point;i++)for(let j=1;j<20&&!point;j++){let x=Math.min(...xs)+(Math.max(...xs)-Math.min(...xs))*i/20,y=Math.min(...ys)+(Math.max(...ys)-Math.min(...ys))*j/20;if(inside(x,y))point=[x,y];}
const body={categoria:'baches',via:'Prueba',material:'Prueba',latitud:point[1],longitud:point[0],photos:[{data:'data:image/jpeg;base64,/9j/',name:'foto.jpg'}]};
const r=await request('/incidencias/api/reportes',{method:'POST',headers,body:JSON.stringify(body)});assert.equal(r.status,201);assert.equal((await r.json()).id,123);assert.equal(uploads,1);assert.equal(write.p_actor,uid);assert.equal((await request('/incidencias/api/reportes',{method:'POST',headers,body:JSON.stringify({...body,latitud:0,longitud:0})})).status,400);console.log('Smoke tests simulados OK');

role='colaborador';
assert.equal((await request('/api/session',{headers})).status,200);
for(const m of ['incidencias','espacios','materiales']){
 assert.equal((await request('/'+m+'/api/reportes',{headers})).status,200);
 assert.equal(lastQuery.get('usuario_id'),'eq.'+uid);
 assert.equal((await request('/'+m+'/api/reportes/999',{headers})).status,404);
 assert.equal((await request('/'+m+'/api/reportes/999',{method:'PUT',headers,body:'{}'})).status,404);
 assert.equal((await request('/'+m+'/api/reportes/999',{method:'DELETE',headers})).status,403);
 assert.equal((await request('/'+m+'/api/export/excel',{headers})).status,403);
 assert.equal((await request('/'+m+'/fotos/'+m+'/x.jpg',{headers})).status,404);
 assert.equal(lastQuery.get('registros.usuario_id'),'eq.'+uid);
}
assert.equal((await request('/usuarios',{headers})).status,403);
assert.equal((await request('/api/usuarios',{headers})).status,403);
const created=await request('/incidencias/api/reportes',{method:'POST',headers,body:JSON.stringify({...body,usuario_id:'otro'})});assert.equal(created.status,201);assert.equal(write.p_actor,uid);
active=false;assert.equal((await request('/incidencias/api/reportes',{headers})).status,401);console.log('Pruebas simuladas de permisos V6 OK');
