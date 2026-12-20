import * as T from "three";
import { glovedGrip } from "./spatial-glove";
import { block, mesh, round, shadow, ink } from "./spatial-mesh";
import type { ExperimentProduceLot } from "@/types/workbench";

export type CuttingProgress = { done:number; count:number; centered:number; mass:number };
type Point = { x:number; z:number };
type Apple = Point & { radius:number; offset?:number; group:T.Group; stroke:Stroke };

export function layout(count:number) {
  const columns=Math.ceil(Math.sqrt(count*1.35));
  const rows=Math.ceil(count/columns);
  const dx=2.2/columns,dz=1.48/rows;
  return Array.from({length:count},(_,i)=>({
    x:(i%columns-(columns-1)/2)*dx,
    z:(Math.floor(i/columns)-(rows-1)/2)*dz-.16,
    radius:Math.min(dx*.44,dz*.4,.23),
  }));
}

// Follow the blade through three gates. A detour around an apple or a
// reversal before reaching the far edge must not count as a cut.
export type Stroke = { direction?:number; middle?:number };
export function crossing(start:Point,end:Point,apple:Point & {radius:number},stroke:Stroke) {
  const dx=end.x-start.x;
  const r=apple.radius;
  const direction=Math.sign(dx);
  const reset=()=>{stroke.direction=undefined;stroke.middle=undefined;};
  if(direction && stroke.direction!==direction)reset();
  if(!direction){
    if(Math.abs(end.z-apple.z)>.74*r)reset();
    return;
  }
  for(const gate of [-.75,0,.75]){
    const t=(apple.x+gate*direction*r-start.x)/dx;
    if(t<0 || t>1)continue;
    const offset=(start.z+t*(end.z-start.z)-apple.z)/r;
    if(Math.abs(offset)>.74){reset();return;}
    if(gate<0)stroke.direction=direction;
    else if(stroke.direction===direction){
      if(gate===0)stroke.middle=offset;
      else return stroke.middle;
    }
  }
  if(Math.abs(end.z-apple.z)>.74*r)reset();
}

function clear(group:T.Group) {
  group.traverse(part=>{
    if(part instanceof T.Mesh){
      part.geometry.dispose();
      part.material.map?.dispose();
      part.material.dispose();
    }
  });
  group.clear();
}

function paint(apple:Apple,index:number) {
  const {group,radius:r,offset}=apple;
  clear(group);
  const color=[0xb83c26,0xdb4b26,0xc73122,0xe29b35][index%4];
  shadow(group,r*3.4,r*3.25);
  if(offset===undefined){
    group.rotation.y=index*2.39;
    const skin=mesh(group,new T.SphereGeometry(r,28,20),color,0,r,0);
    skin.scale.y=.94;
    const stem=round(group,0x714832,1.98*r,.065*r,.52*r);
    stem.rotation.z=.23;
    const leaf=mesh(group,new T.SphereGeometry(r,14,8),0x6a913b,.29*r,2*r,.08*r);
    leaf.scale.set(.36,.055,.15);
    leaf.rotation.y=.35;
    return;
  }
  group.rotation.y=0;
  for(const sign of [-1,1]){
    const half=new T.Group();
    group.add(half);
    const theta=Math.acos(sign*offset);
    const skin=mesh(half,new T.SphereGeometry(r,28,18,0,Math.PI*2,0,theta),color,0,0,0);
    skin.rotation.x=sign*Math.PI/2;
    const flesh=mesh(half,new T.CircleGeometry(Math.sin(theta)*r*.975,32),0xffe6af,0,0,offset*r);
    flesh.rotation.y=sign>0?Math.PI:0;
    for(const dx of [-.16,.16]){
      const seed=mesh(half,new T.SphereGeometry(r*.082,8,6),0x664332,dx*r,0,(offset-sign*.01)*r);
      seed.scale.y=1.55;
    }
    half.rotation.x=sign*.62;
    half.position.set(0,r,sign*r*.21);
  }
}

export function cuttingBoard(board:T.Group) {
  const fruit=new T.Group();
  board.add(fruit);
  fruit.position.y=.17;
  fruit.userData.fruit=true;
  const blade=new T.Group();
  board.add(blade);
  blade.visible=false;
  // The tip tracks the cursor. The handle extends towards the operator.
  block(blade,0x9caebd,.24,0,0,.49,.108,.024);
  block(blade,0xf5fbff,.24,-.05,0,.49,.018,.026);
  block(blade,ink,.68,0,0,.41,.105,.09);
  const glove=glovedGrip(.09,.8);
  glove.scale.setScalar(.42);
  glove.rotation.z=Math.PI/2;
  glove.position.set(.84,.018,0);
  blade.add(glove);
  const marker=mesh(blade,new T.RingGeometry(.024,.033,24),0x00b8a1,0,0,0);
  marker.rotation.x=-Math.PI/2;
  let apples:Apple[]=[];
  let key="",mass=0,confirmed=false;
  let start:Point|undefined;
  let pending:{key:string;offsets:(number|undefined)[]}|undefined;
  function save(offsets:(number|undefined)[]){
    try{localStorage.setItem(key,JSON.stringify(offsets));}catch{}
  }
  const progress=():CuttingProgress=>({
    count:apples.length, mass,
    done:apples.filter(a=>a.offset!==undefined).length,
    centered:apples.filter(a=>Math.abs(a.offset??1)<.25).length
  });
  function sync(id:string,lot?:ExperimentProduceLot) {
    const next=lot ? "betalab:cuts:"+id+":"+lot.id : "";
    const cut=lot?.materialState==="cut";
    if(cut && pending?.key===next){
      save(pending.offsets);
      pending=undefined;
    }
    if(next===key && cut===confirmed)return;
    start=undefined;
    confirmed=cut;
    key=next;
    clear(fruit);
    apples=[];
    if(!lot)return;
    mass=lot.totalMassG;
    let saved:unknown;
    try{saved=JSON.parse(localStorage.getItem(key)??"null");}catch{}
    apples=layout(Math.max(1,lot.unitCount??1)).map((cell,i)=>{
      const group=new T.Group();
      fruit.add(group);
      group.position.set(cell.x,0,cell.z);
      const value=Array.isArray(saved)?saved[i]:null;
      const offset=Number.isFinite(value) && Math.abs(value)<=.74?value:cut?0:undefined;
      const apple={...cell,group,offset,stroke:{}};
      paint(apple,i);
      return apple;
    });
    fruit.userData.transfer=cut?"grind":"slice";
    fruit.userData.fruit=!cut;
  }
  function move(point:Point & {eye:number}) {
    const r=apples[0].radius;
    const height=.17+r*(start?1:2.6);
    const scale=(point.eye-height)/(point.eye-.17-r);
    blade.position.set(point.x*scale,height,point.z*scale);
    blade.rotation.y=-.09;
    if(!start)return;
    let changed=false;
    apples.forEach((apple,i)=>{
      if(apple.offset!==undefined || !start)return;
      const offset=crossing(start,point,apple,apple.stroke);
      if(offset===undefined)return;
      apple.offset=offset;
      paint(apple,i);
      changed=true;
    });
    start=point;
    if(changed){
      const result=progress();
      // Keep the last stroke retryable if the server rejects the cut.
      const offsets=apples.map(a=>a.offset);
      if(result.done<result.count)save(offsets);
      else pending={key,offsets};
      return result;
    }
  }
  return {sync,progress,move,
    get height(){return .17+apples[0].radius;},
    begin(point:Point & {eye:number}){
      for(const apple of apples)apple.stroke={};
      start=point;
      move(point);
    },
    release(){start=undefined;},
    open(){blade.visible=true;},
    close(){
      blade.visible=false;
      start=undefined;
      if(!confirmed && apples.length && progress().done===apples.length){
        // Rebuild from the authoritative status on the next sync.
        key="";
      }
    },
    get lot(){return key;},
    get active(){return blade.visible;},
    get available(){return !confirmed && apples.length>0;},
  };
}
