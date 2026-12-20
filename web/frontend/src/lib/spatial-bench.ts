import type { CuttingProgress } from "./spatial-cutting";
import { interior } from "./spatial-interior";
import { player } from "./spatial-player";
import { pourLimit, tilt } from "./spatial-pour";
import * as T from "three";
import { block,round,mesh,shadow,ring,lettering,ink,white,blue } from "./spatial-mesh";
import { glovedGrip } from "./spatial-glove";
import { equipment } from "./spatial-equipment";

import type { ExperimentWorkspaceWidgetId as Device } from "@/types/workbench";
import type { Experiment } from "@/types/experiment";
import type { Vessel } from "./glass";

import { supplies } from "./studio";

export type Fixture = keyof typeof supplies | "pipette" | "inventory";
import type { Transfer } from "./spatial-sample";
export type Hit = { fruit?:boolean; control?:"take"|"start"|"tare"; board?:boolean; mat?:boolean; accept?:boolean; meter?:string; transfer?:Transfer; device?:Device; id?: string; lid?: boolean; fixture?: Fixture };
type Actions = {
  cutting:(progress?:CuttingProgress)=>void;
  busy:()=>boolean;
  locked:(active:boolean)=>void;
  drop:()=>void;
  message:(value:string)=>void;
  holding:(kind?:Transfer)=>void;
  transfer:(kind:Transfer)=>void;
  station: (id:Device, vessel?:string,control?:Hit["control"]) => void;
  select: (v:Vessel) => void;
  bay: (index:number) => void;
  cap: (v: Vessel) => void;
  pour: (a: string, b: string,amount:number,unit:"g"|"mL") => void;
  interact: (fixture: Fixture) => void;
  pipette: (v: Vessel) => void;
  hover: (hit: Hit, x: number, y: number) => void;
};
type Position = { x: number; z: number };
const clamp = T.MathUtils.clamp;
// A printed work surface keeps the markings legible at grazing angles.
function workSurface(scene: T.Scene) {
  const panel = document.createElement("canvas");
  panel.width = 2048;
  panel.height = 896;
  const c = panel.getContext("2d")!;
  const finish = c.createLinearGradient(0,0,1800,780);
  finish.addColorStop(0,"#a4bfce");
  finish.addColorStop(.33,"#d4e4ee");
  finish.addColorStop(.82,"#ebf3f8");
  finish.addColorStop(1,"#b6d2e0");
  c.beginPath();
  c.roundRect(2,2,2044,892,64);
  c.fillStyle=finish;
  c.fill();
  c.lineWidth=4;
  c.strokeStyle="#81a6bc";
  c.stroke();
  c.beginPath();
  c.roundRect(15,15,2018,866,54);
  c.strokeStyle="#f1fbff";
  c.stroke();
  c.fillStyle="#4a79964f";
  for (let x=64;x<2048;x+=48) for(let y=64;y<880;y+=48) c.fillRect(x,y,3,3);
  const texture=new T.CanvasTexture(panel);
  texture.colorSpace=T.SRGBColorSpace;
  texture.anisotropy=4;
  const surface = new T.Mesh(new T.PlaneGeometry(10.98,4.35),
    new T.MeshBasicMaterial({map:texture,alphaTest:.5}));
  surface.rotation.x=-Math.PI/2;
  surface.position.set(0,.002,.59);
  scene.add(surface);
}

function laboratory(scene: T.Scene,fr:boolean) {
  const fixtures: T.Group[] = [];
  function fixture(kind: Fixture, x: number, y: number, z: number) {
    const group = new T.Group();
    group.position.set(x,y,z);
    group.userData.fixture = kind;
    scene.add(group);
    fixtures.push(group);
    return group;
  }
  scene.background = new T.Color(0xdceaf4);
  scene.add(new T.HemisphereLight(0xfffcf4, 0xb5cce6, 1.65));
  const key = new T.DirectionalLight(0xfff9ee, 2);
  key.position.set(-5,9,5);
  scene.add(key);
  const back = new T.DirectionalLight(0xbde9ff,1.5);
  back.position.set(1,3,-4);
  scene.add(back);
  interior(scene,fr);
  workSurface(scene);
  for(const x of [-4.18,-1.4,1.4,4.18]){
    const door=fixture("inventory",x,3.73,-3.97);
    block(door,white,0,0,0,2.75,2,.75);
    block(door,ink,0,-.84,.4,.83,.07,.11);
  }
  block(scene,0xe6f4fd,0,1.1,-3.46,11.4,.13,1.26);
  block(scene,0x326b9e,0,1.05,-2.85,11.4,.08,.04);
  block(scene,white,0,2.68,-3.54,11.4,.12,1.16);
  mesh(scene,new T.BoxGeometry(11.4,.05,.12),0xffffff,0,2.59,-3).material.emissive.set(0xa6c6d9);
  // Decanted stocks. The stripe, cap and printed code identify each reagent.
  for (const [kind, x, code, tint, glass] of [
    ["water",-1.02,"H₂O",0x087ead,0x86c8dd],
    ["solvent",.16,"ACN",0x7855ab,0x914921],
  ] as const) {
    const bottle = fixture(kind,x,1.17,-3.30);
    round(bottle,glass,.355,.318,.69);
    round(bottle,glass,.771,.16,.154,.318);
    round(bottle,tint,.938,.181,.178);
    ring(bottle,white,.872,.182,.008);
    round(bottle,white,.359,.321,.454);
    round(bottle,tint,.54,.324,.075);
    lettering(bottle,code,.52,.161,0,.341,.325);
    shadow(bottle,1.26,.86);
  }
  const jar = fixture("jar",1.56,1.17,-3.32);
  round(jar,white,.338,.404,.67);
  round(jar,0x0d7880,.726,.421,.146);
  ring(jar,0x84b9b8,.79,.407,.013);
  lettering(jar,"2 L",.55,.18,0,.333,.407);
  shadow(jar,1.44,.95);
  for (const x of [-3.9,3.97]) {
    const bay = fixture("inventory",x,1.17,-3.35);
    block(bay,0xb4cbdb,0,.35,0,2.16,.68,.94,.055);
    for(const y of [.19,.51]) {
      block(bay,white,0,y,.477,2.08,.296,.04);
      block(bay,ink,0,y,.52,.47,.057,.06);
    }
    shadow(bay,2.6,1.34);
  }
  for(const x of [-4.6,-1.55,1.55,4.6]) {
    block(scene,white,x,.67,-3.53,1.16,.45,.12);
    for(const dx of [-.25,.25]) {
      const plug = round(scene,0x9cb5c9,.67,.15,.06);
      plug.rotation.x = Math.PI/2;
      plug.position.set(x+dx,.67,-3.46);
      for(const pin of [-.055,.055]) block(scene,ink,x+dx+pin,.67,-3.42,.022,.057,.01);
    }
  }
  const rack = fixture("tube",-3.61,0,-2.16);
  shadow(rack,3.5,1.7);
  for(const y of [.08,.44]) block(rack,0x14558a,0,y,0,2.36,.085,.89);
  for (const x of [-1.12,1.12]) block(rack,blue,x,.26,0,.13,.44,.86);
  for(let i=0;i<6;i++) for (const z of [-.2,.2]) {
    const x = (i-2.5)*.341;
    round(rack,0x203e6c,.49,.136,.02).position.set(x,.49,z);
    const small = i>=3;
    const tube = fixture(small?"vial":"tube",x-3.61,.14,z-2.16);
    const h = small?.53:.91;
    round(tube,0xabcddd,h/2,.116,h);
    round(tube,small?0x0e8e89:blue,h+.04,.131,.109);
    round(tube,white,h-.1,.117,.11);
  }
  const vialBay=fixture("vial",-3.10,.265,-1.695);
  block(vialBay,0x0b807c,0,0,0,1.01,.26,.055);
  lettering(vialBay,"2 mL",.79,.187,0,0,.032);
  lettering(rack,"50 mL",.84,.187,-.543,.27,.459);
  const stand = fixture("pipette",3.70,0,-2.14);
  shadow(stand,2.65,1.48);
  block(stand,ink,0,.07,0,1.53,.14,.87,.065);
  block(stand,white,0,.92,-.27,.14,1.78,.18);
  block(stand,0x7493ad,0,1.69,0,.76,.095,.66);
  lettering(stand,"P1000",.86,.13,0,.083,.444);
  const pipette = fixture("pipette",3.70,1.68,-1.92);
  pipette.rotation.x=-.19;
  round(pipette,white,-.17,.155,.84,.114);
  round(pipette,0x009b98,.245,.163,.137);
  round(pipette,white,.4,.055,.22);
  round(pipette,0x027e80,.53,.127,.07);
  round(pipette,0x63849b,-.78,.078,.42,.045);
  round(pipette,0xedfaff,-1.16,.055,.34,.012,.34);
  block(pipette,ink,0,-.05,.134,.137,.24,.02);
  lettering(pipette,"µL",.112,.079,0,-.05,.154);
  const dose = round(pipette,0x08b5cf,-1.17,.036,.30,.008);
  dose.visible=false;
  const home = pipette.position.clone();
  for (let i=0;i<=80;i++) {
    const size = i%10===0?.19:i%5===0?.12:.065;
    mesh(scene,new T.BoxGeometry(.012,.004,size),0x6c92af,(i-40)*.12,.004,3.32-size/2);
  }
  lettering(scene,"β   B E T A L A B",1.56,.28,0,.012,2.92).rotation.x=-Math.PI/2;
  return { fixtures, pipette, dose, home };
}

function glassware(v: Vessel) {
  const root = new T.Group(), body = new T.Group(), cap = new T.Group();
  root.add(body,cap);
  const jar = v.kind==="jar", vial=v.kind==="vial";
  const r = jar?.77:vial?.29:.38, h = jar?1.82:vial?1.12:2.08;
  const neck = vial?.195:jar?.65:r;
  const bottom = v.kind==="tube"?.39:.05;
  const mouth = h-.24;
  const profile = [[.01,.04],[r*.94,bottom],[r,bottom+.042],[r,mouth-.14],[neck,mouth],[neck,h],[neck-.032,h],[neck-.032,mouth],[r-.032,mouth-.14],[r-.032,bottom+.06],[.01,.085]];
  const shell = mesh(body,new T.LatheGeometry(profile.map(([x,y])=>new T.Vector2(x,y)),56),0x8cc2dd,0,0,0,.28);
  shell.material.side = T.DoubleSide;
  shell.material.roughness=.12;
  for (const y of [h,h-.05,h-.1]) ring(body,0x96bfd2,y,neck,.013);
  ring(body,0x86a5bd,bottom+.025,r*.973,.016);
  if (!jar && !vial) {
    const stand=new T.Group();
    stand.name="stand";
    body.add(stand);
    round(stand,0x2d6797,.07,.51,.14);
    round(stand,0x6292ad,.22,.35,.24,.455);
    ring(stand,0x477091,.34,.33,.04);
  }
  const depth = (mouth-.14-bottom)/v.capacity;
  root.userData.bottom=bottom;root.userData.depth=depth;
  const solids = Math.min(v.capacity,v.powder*2+(v.pellet??0));
  const base = bottom+solids*depth;
  const fluid=new T.Group();
  body.add(fluid);
  fluid.name="fluid";
  if (solids > 0) round(v.liquid?body:fluid, v.pellet?0x96663f:0xf2bd70,(bottom+base)/2,r-.041,base-bottom);
  if(v.liquid>0) {
    const height = Math.min(v.liquid,v.capacity-solids)*depth;
    const liquid = round(fluid,parseInt(v.color.slice(1),16),base+height/2,r-.045,height,r-.045,.85);
    liquid.material.roughness=.17;
    ring(fluid,0xddfaff,base+height,r-.055,.009);
  }
  for(let i=1;i<=10;i++) {
    const line = block(body,0x396581,.085,bottom+(mouth-.14-bottom)*i/10,r-.001,i%2===0?.18:.09,.013,.012);
    line.rotation.y=.23;
  }
  block(body,0xe1f6ff,-r*.56,(mouth+bottom)/2,r*.83,.028,mouth-bottom-.18,.018);
  lettering(body,v.slot.replace("station_", "S") + "  ·  " + v.capacity+" mL",1.14,.245,0,.015,r+.35).rotation.x = -Math.PI/2;
  shadow(body,r*4,r*3.3).position.x=.12;
  cap.name = "cap";
  cap.userData.cap = true;
  root.userData.height = h;
  root.userData.glassRadius=r;
  root.userData.radius = jar ? .78 : vial ? .32 : .51;
  root.userData.sealed = v.sealed;
  const cr = neck+.046;
  round(cap,vial || jar ? 0x087f82 : blue,.11,cr,.215);
  for(let i=0;i<42;i++){
    const a=2*Math.PI*i/42;
    const rib=mesh(cap,new T.BoxGeometry(.017,.167,.018),vial || jar ? 0x3fb7af : 0x4b95d0,Math.sin(a)*cr,.11,Math.cos(a)*cr);
    rib.rotation.y=a;
  }
  ring(cap,0x63acde,.218,cr*.86,.011);
  if (v.sealed) cap.position.y=h-.115;
  else {
    cap.position.set(-r-cr-.12,0,.26);
    shadow(body,cr*3.5,cr*3.5).position.copy(cap.position).y=.007;
  }
  root.userData.id=v.id;
  return root;
}

function release(group: T.Object3D) {
  group.traverse(object => {
    if (!(object instanceof T.Mesh)) return;
    object.geometry.dispose();
    object.material.map?.dispose();
    object.material.dispose();
  });
}

export function spatialScene(canvas: HTMLCanvasElement, id: string, actions: Actions, fr:boolean) {
  const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false});
  renderer.setPixelRatio(Math.min(2,window.devicePixelRatio));
  const scene=new T.Scene();
  const lab = laboratory(scene,fr);
  const room = equipment(scene,fr);
  let heldId:string|undefined;
  const camera = new T.PerspectiveCamera(57,1,.05,70);
  const ray = new T.Raycaster(), plane = new T.Plane(new T.Vector3(0,1,0),0);
  let lastSnapshot:Experiment|undefined;
  let lastMass:number|null|undefined;
  const models = new Map<string,T.Group>();
  const cache = new Map<string,string>();
  let items: Vessel[]=[];
  const render = () => renderer.render(scene,camera);
  const animations = new Map<string, number>();
  const stop = (key: string) => {
    const frame = animations.get(key);
    if(frame !== undefined) cancelAnimationFrame(frame);
    animations.delete(key);
  };
  function turnCap(key: string, model: T.Group, from: T.Vector3) {
    if(matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const cap = model.getObjectByName("cap")!;
    const to = cap.position.clone();
    const start = performance.now();
    const animate = (now: number) => {
      const t = clamp((now-start)/390,0,1);
      const u = model.userData.sealed ? 1-t : t;
      const travel = T.MathUtils.smoothstep(u, .18, .95);
      cap.position.lerpVectors(from,to,model.userData.sealed ? 1-travel : travel);
      cap.position.y += .75 * Math.sin(Math.PI * u);
      cap.rotation.y = 2*Math.PI*T.MathUtils.smoothstep(u,0,.4);
      render();
      if(t<1) animations.set(key,requestAnimationFrame(animate));
      else animations.delete(key);
    };
    animate(start);
  }
  function hasRoom(model: T.Group) {
    if(Math.hypot(model.position.x-4.56,model.position.z+.11)<.76+model.userData.radius)return false;
    for(const other of models.values()) {
      if(other===model) continue;
      const dx=model.position.x-other.position.x, dz=model.position.z-other.position.z;
      if(Math.hypot(dx,dz)<model.userData.radius+other.userData.radius+.06) return false;
    }
    return true;
  }
  function showGrip(model:T.Group,active:boolean) {
    let glove=model.getObjectByName("glove");
    if(active && !glove) {
      glove=glovedGrip(model.userData.glassRadius,model.userData.height);
      glove.name="glove";
      model.add(glove);
    }
    if(glove) glove.visible=active;
    const stand=model.getObjectByName("stand");
    if(stand)stand.visible=!active;
    model.getObjectByName("cap")!.visible=!active || model.userData.sealed;
    model.traverse(part=>{
      if(part instanceof T.Mesh && part.geometry instanceof T.PlaneGeometry)part.visible=!active;
    });
  }
  let usingPipette=false;
  let highlighted:T.Object3D|undefined;
  let payload:{kind:Transfer; original:T.Object3D; hand:T.Group}|undefined;
  let pouring:ReturnType<typeof tilt>|undefined;
  let receiving:T.Group|undefined;
  function illuminate(object:T.Object3D|undefined,color:number){
    object?.traverse(part=>{
      if(part instanceof T.Mesh && part.material instanceof T.MeshStandardMaterial)
        part.material.emissive.setHex(color);
    });
  }
  function highlight(object?:T.Object3D) {
    if(object===highlighted)return;
    illuminate(highlighted,0);
    highlighted=object;
    room.lid.rotation.x=object?.userData.device==="trash"?-1.22:0;
    illuminate(object,0x11495e);
  }
  function handPose(model:T.Group,height:number){
    const distance=2;
    const width=Math.min(1,camera.aspect)*distance/camera.zoom;
    model.scale.setScalar(.24*width);
    model.rotation.set(0,camera.rotation.y,0);
    model.position.set(-width*.31,-width*.30,-distance).applyQuaternion(camera.quaternion).add(camera.position);
    model.position.y-=height*model.scale.y*.38;
  }
  function draw(){

    const carried=heldId && models.get(heldId);
    if(carried && !pouring)handPose(carried,carried.userData.height);
    if(payload)handPose(payload.hand,1.08);
  }
  function clearPayload(){
    if(room.cutting.active){
      room.cutting.close();
      room.knife.visible=true;
      actions.cutting();
      if(lastSnapshot)room.sync(lastSnapshot,lastMass);
      controls.cutting();
    }
    if(!payload)return;
    payload.original.visible=true;
    payload.hand.removeFromParent();
    // The sample clone shares buffers with its original.
    release(payload.hand.children[1]);
    payload=undefined;
    actions.holding();
    if(lastSnapshot)room.sync(lastSnapshot,lastMass);
    draw(); render();
  }
  function takeSample(kind:Transfer,original:T.Object3D){
    highlight();
    const hand=new T.Group();
    if(kind==="unpack")original=room.handful;
    const copy=original.clone();
    copy.position.set(0,0,0);
    if(kind==="unpack")copy.position.y=-.54;
    if(kind==="ticket")copy.position.set(0,.54,.32);

    hand.add(copy,glovedGrip(kind==="ticket"?.31:.44,1.12));
    scene.add(hand);
    payload={kind,original,hand};
    actions.holding(kind);
    if(lastSnapshot)room.sync(lastSnapshot,lastMass,kind);
    original.visible=false;
    draw();
  }
  function pick(x:number,y:number){
    ray.setFromCamera(new T.Vector2(x,y),camera);
    ray.far=11.8;
    const roots=Array.from(models.values()).filter(o=>o.userData.id!==heldId);
    roots.push(...room.devices,...lab.fixtures.filter(o=>!usingPipette || o!==lab.pipette));
    const contact=ray.intersectObjects(roots,true).find(h=>{
      let node:T.Object3D|null=h.object;
      while(node){if(!node.visible)return false;node=node.parent;}
      return h.object.userData.transfer || !(h.object instanceof T.Mesh && h.object.geometry instanceof T.PlaneGeometry);
    });
    let part=contact?.object, lid=false, sample:T.Object3D|undefined;
    while(part && !part.userData.id && !part.userData.fixture && !part.userData.device){
      if(part.userData.transfer)sample=part;
      lid ||= !!part.userData.cap;
      part=part.parent??undefined;
    }
    const hit:Hit={fruit:sample?.userData.fruit,control:contact?.object.userData.control,transfer:sample?.userData.transfer,device:part?.userData.device,
      id:part?.userData.id,fixture:part?.userData.fixture,lid,board:part?.userData.board};
    const point=ray.ray.intersectPlane(plane,new T.Vector3());
    if(!part && point && Math.abs(point.x)<4.8 && point.z>=-1.05 && point.z<=2.1 &&
      point.distanceTo(camera.position)<=ray.far) hit.mat=true;
    if(payload) {
      const k=payload.kind;
      hit.accept=k==="bag"?hit.device==="gross_balance":k==="ticket"?hit.transfer==="weighed":
        k==="grind"?hit.device==="grinder":k==="slice"?!!hit.fruit:!!hit.board;
    }
    return {hit,part,sample,point};
  }
  function aim(x:number,y:number){
    if(room.cutting.active){
      const progress=room.cutting.move(boardPoint(x,y));
      if(progress){
        actions.cutting(progress);

      }
      render();
      return;
    }
    if(pouring && receiving){
      const offset=receiving.position.clone().project(camera);
      if(Math.abs(offset.x)>.98 || offset.y < -1.25 || offset.y>1 || offset.z>1 ||
         receiving.position.distanceTo(camera.position)>12)finish();
      else {render();return;}
    }
    const {hit,part,sample}=pick(x,y);
    highlight(hit.accept===false?undefined:sample??(hit.lid?part?.getObjectByName("cap"):part));
    if(usingPipette){
      if(part?.userData.id && !hit.lid && !part.userData.sealed){
        lab.pipette.rotation.z=-.16;
        lab.pipette.position.copy(part.position).add(new T.Vector3(.212,part.userData.height+1.1,0));
      }else{
        lab.pipette.rotation.z=-.414;
        lab.pipette.position.set(.82,.08,-3).applyQuaternion(camera.quaternion).add(camera.position);
      }
    }
    actions.hover(hit,(x+1)*canvas.clientWidth/2,(1-y)*canvas.clientHeight/2);
    render();
  }
  function place(key:string,position:Position){
    const model=models.get(key);
    if(!model)return;
    const {x,z}=position;
    const before=model.position.clone();
    model.position.set(x,0,z);
    if(!hasRoom(model)){model.position.copy(before);actions.message(fr?"Emplacement occupé":"Space occupied");return;}
    model.userData.rest=model.position.clone();
    try {localStorage.setItem("betalab:3d:"+id+":"+key,JSON.stringify([x,z]));}catch{}
    actions.drop();
  }
  function boardPoint(x:number,y:number){
    const scale=camera.position.y-room.cutting.height;
    const half=scale*Math.tan(camera.fov*Math.PI/360);
    return {x:x*half*camera.aspect,z:-y*half,eye:camera.position.y};
  }
  function use(x:number,y:number){
    if(room.cutting.active){
      room.cutting.begin(boardPoint(x,y));
      render();
      return;
    }
    if(pouring)return;
    const {hit,sample,point}=pick(x,y);
    const {device,transfer,fixture,lid}=hit;
    const target=items.find(v=>v.id===hit.id);
    if(actions.busy() && (payload || heldId || !transfer || transfer==="unseal"))return;
    actions.message("");
    if(payload){
      if(hit.accept){
        const kind=payload.kind;
        clearPayload();
        actions.transfer(kind);
      }
      return;
    }
    if(heldId){
      const source=items.find(v=>v.id===heldId);
      if(!source)return;
      if(hit.mat && point)place(heldId,point);
      else if(device)actions.station(device,heldId);
      else if(target){
        if(lid){actions.cap(target);return;}
        if(source.sealed || target.sealed || target.kind==="jar" || !pourLimit(source,target)){
          actions.message(fr?"Vérifie les bouchons, le contenu et la capacité du tube ou de la fiole.":"Check caps, contents and tube or vial capacity.");
          return;
        }
        const model=models.get(source.id)!;
        model.scale.setScalar(1);
        receiving=models.get(target.id)!;
        pouring=tilt(scene,model,receiving,source,target,
          text=>{actions.hover({meter:text},canvas.clientWidth/2,canvas.clientHeight/2);render();},
          (amount,unit)=>actions.pour(source.id,target.id,amount,unit));
      }
      return;
    }
    if(usingPipette && !target && fixture!=="pipette")return;
    if(transfer && sample){
      if(hit.fruit){actions.message(fr?"Prends le couteau.":"Pick up the knife.");return;}
      if(transfer==="slice"){
        if(!room.cutting.available){
          actions.message(fr?"Pose des fruits entiers sur la planche.":"Place whole fruit on the board.");
          return;
        }
        highlight();
        room.knife.visible=false;
        room.cutting.open();
        actions.cutting(room.cutting.progress());
        actions.hover({},0,0);
        controls.cutting(room.board.position);
        return;
      }
      if(transfer==="unseal")actions.transfer(transfer);
      else takeSample(transfer,sample);
    }else if(target){
      if(lid)actions.cap(target);
      else if(usingPipette)actions.pipette(target);
      else actions.select(target);
    }else if(fixture){
      if(fixture==="inventory")controls.unlock();
      actions.interact(fixture);
    }else if(device){
      if(!hit.control)controls.unlock();
      actions.station(device,undefined,hit.control);
    }
    aim(x,y);
  }
  function finish(){
    room.cutting.release();
    if(room.cutting.active){
      const {done,count}=room.cutting.progress();
      if(done===count){
        clearPayload();
        actions.transfer("slice");
      }
    }
    if(!pouring)return;
    receiving=undefined;
    const end=pouring;
    pouring=undefined;
    end();
    draw(); render();
    actions.hover({},0,0);
  }
  const controls=player(canvas,camera,{draw,render,aim,use,release:finish,bay:actions.bay,
    locked:actions.locked,drop:()=>{finish();clearPayload();actions.drop();}});
  const resize=()=>{
    if(!canvas.clientWidth || !canvas.clientHeight)return;
    renderer.setSize(canvas.clientWidth,canvas.clientHeight,false);
    controls.refresh();
  };
  const observer=new ResizeObserver(resize);
  observer.observe(canvas);
  resize();
  return {
    travel:controls.travel, stopTravel:controls.unlock, monitor:controls.monitor,
    reset:controls.reset, clearPayload,
    carry(key?:string){
      const model=key && models.get(key);
      if(heldId===key && (!model || model.getObjectByName("glove")))return;
      const old=heldId && models.get(heldId);
      if(old){
        old.position.copy(old.userData.rest);
        old.rotation.set(0,0,0);
        old.scale.setScalar(1);
        showGrip(old,false);
      }
      heldId=key;
      if(model)showGrip(model,true);
      controls.refresh();
    },
    equip(active: boolean, loaded: boolean) {
      if(active===usingPipette && loaded===lab.dose.visible) return;
      if(active!==usingPipette) {
        lab.pipette.position.copy(active ? new T.Vector3(2.5,2.4,.4) : lab.home);
        lab.pipette.rotation.set(active?0:-.19,0,active?-.414:0);
      }
      usingPipette=active;
      lab.dose.visible=loaded;
      render();
    },
    sync(list:Vessel[],exp:Experiment,net?:number|null) {
      if(lastSnapshot===exp && lastMass===net)return;
      if(pouring && [heldId,receiving?.userData.id].some(key=>
        cache.get(key)!==JSON.stringify(list.find(v=>v.id===key)))){
        pouring(true);
        pouring=undefined;
        receiving=undefined;
      }
      lastSnapshot=exp;
      lastMass=net;
      const previousLot=room.cutting.lot;
      room.sync(exp,net,payload?.kind);
      if(room.cutting.active && (!room.cutting.available || previousLot!==room.cutting.lot))clearPayload();
      if(payload)payload.original.visible=false;
      if(heldId && !list.some(v=>v.id===heldId)) heldId=undefined;
      items=list;

      for(const [key,model] of models) if(!list.some(item=>item.id===key)){
        stop(key); scene.remove(model); release(model); models.delete(key);cache.delete(key);
      }
      list.forEach((v,i)=>{
        const signature=JSON.stringify(v);
        if(cache.get(v.id)===signature) return;
        stop(v.id);
        const old=models.get(v.id);
        const model=glassware(v);
        const x=[-1.25,1.55,-3.65,4.2][i%4];
        model.position.set(x,0,[0,0,1.7,1.7,1.7,1.7,0,0][i] ?? -1.05);
        if(old) {
          model.position.copy(old.userData.rest);
          scene.remove(old); release(old);
        } else try {
          const saved=JSON.parse(localStorage.getItem("betalab:3d:"+id+":"+v.id)??"null");
          if(saved && saved.length===2 && saved.every(Number.isFinite)) model.position.set(saved[0],0,saved[1]);
        } catch {}
        if(!old && !hasRoom(model)) {
          search: for (const z of [0,1.66,-1.05,2.1]) for (const x of [-1.25,1.55,-3.65,4.2,0,2.87,-2.45]) {
            model.position.set(x,0,z);
            if(hasRoom(model)) break search;
          }
        }
        model.userData.rest=model.position.clone();
        if(v.id===heldId)showGrip(model,true);
        cache.set(v.id,signature);
        models.set(v.id,model);
        scene.add(model);
        if(old && old.userData.sealed!==v.sealed) turnCap(v.id,model,old.getObjectByName("cap")!.position);
      });
      controls.refresh();
    },
    dispose(){
      pouring?.(true);
      pouring=undefined;
      controls.dispose();
      animations.forEach(cancelAnimationFrame);
      observer.disconnect();
      release(scene);
      renderer.dispose();
    },
  };
}
