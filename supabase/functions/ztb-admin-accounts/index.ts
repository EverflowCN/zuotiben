const base=Deno.env.get('SUPABASE_URL')!;
const service=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const headers={'Access-Control-Allow-Origin':'https://zuotiben.top','Access-Control-Allow-Methods':'POST, OPTIONS','Access-Control-Allow-Headers':'authorization,apikey,content-type','Cache-Control':'no-store'};
const reply=(result:string,status=200)=>Response.json({result},{status,headers});
Deno.serve(async(req)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers});
 if(req.method!=='POST')return reply('method',405);
 const bearer=req.headers.get('Authorization')||'';
 if(!bearer.startsWith('Bearer '))return reply('login',401);
 const post=(path:string,body:unknown,authorization=bearer)=>fetch(base+path,{method:'POST',headers:{apikey:service,Authorization:authorization,'Content-Type':'application/json'},body:JSON.stringify(body)});
 const rpc=(op:string,args:unknown={})=>post('/rest/v1/rpc/ztb_manage',{op,args});
 try{
 const user=await fetch(base+'/auth/v1/user',{headers:{apikey:service,Authorization:bearer}});
 if(!user.ok)return reply('login',401);
 if((await user.json()).app_metadata?.role!=='owner')return reply('owner',403);
 const permission=await rpc('read');
 if(!permission.ok||!(await permission.json()).owner)return reply('owner',403);
 const {op,args}=await req.json();
 if(op==='invite'){
 const email=String(args?.email||'').trim().toLowerCase(),dispatch=crypto.randomUUID();
 const reserved=await rpc('reserve_mail',{email,dispatch});
 if(!reserved.ok)return reply(reserved.status===409?'exists':'invalid',reserved.status===409?409:400);
 const sent=await post('/auth/v1/invite?redirect_to=https%3A%2F%2Fzuotiben.top%2Fmanage%2F',{email},'Bearer '+service);
 if(!sent.ok){
 await rpc('undo_mail',{email,dispatch});
 return reply('delivery',sent.status===429?429:422)
 }
 return reply('invited')
 }
 if(op!=='create')return reply('invalid',400);
 const name=String(args?.name||'').trim().toLowerCase(),password=args?.password;
 if(!/^[a-z0-9][a-z0-9_-]{3,29}$/.test(name)||typeof password!=='string'||password.length<12||new TextEncoder().encode(password).length>72)return reply('invalid',400);
 const email=name+'@admin.zuotiben.invalid';
 const created=await post('/auth/v1/admin/users',{email,password,email_confirm:true,app_metadata:{role:'user',ztb_login:true}},'Bearer '+service);
 if(!created.ok){
 const error=await created.json().catch(()=>({}));
 return ['email_exists','user_already_exists'].includes(error.error_code)?reply('exists',409):reply('invalid',422)
 }
 const account=await created.json();
 if(!account.id||account.email!==email)return reply('partial',502);
 const grant=await rpc('grant',{email,expected_uid:account.id});
 return grant.ok?reply('created'):reply('partial',502);
 }catch{return reply('unavailable',503)}
});