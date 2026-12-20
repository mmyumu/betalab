import { ConvexGeometry } from "three/examples/jsm/geometries/ConvexGeometry.js";
import * as T from "three";
import { occupiedVolume, type Vessel } from "./glass";
import { flow, rad } from "./pouring";
import { round } from "./spatial-mesh";

export function pourLimit(a:Vessel,b:Vessel) {
  const dry=!a.liquid;
  return Math.max(0,Math.min(dry?a.powder:a.liquid,(b.capacity-occupiedVolume(b))/(dry?2:1)));
}

// Rotate around the lower lip. Only the released dose is committed to the server.
export function tilt(scene:T.Scene,source:T.Group,target:T.Group,a:Vessel,b:Vessel,
  meter:(text:string)=>void,complete:(amount:number,unit:"g"|"mL")=>void) {
  const dry=!a.liquid,unit=dry?"g":"mL";
  const limit=pourLimit(a,b);
  const lip=new T.Vector3(source.userData.glassRadius,source.userData.height,0);
  const spout=target.position.clone().add(new T.Vector3(0,target.userData.height+.57,0));
  const color=dry?0xe8b45d:parseInt(a.color.slice(1),16);
  const upright=source.getObjectByName("fluid")!;
  upright.visible=false;
  const body=new T.Mesh(new T.BufferGeometry(),new T.MeshStandardMaterial({color,opacity:.83,transparent:true}));
  source.add(body);
  const stream=round(scene,color,spout.y-.38,.044,.76,.028,.9);
  stream.position.x=spout.x;stream.position.z=spout.z;
  const level=target.userData.bottom+occupiedVolume(b)*target.userData.depth;
  const fill=round(target,color,level,target.userData.glassRadius-.05,1,undefined,.8);
  let frame=0,amount=0,elapsed=0,previous=performance.now();
  function tick(now:number){
    const dt=T.MathUtils.clamp((now-previous)/1000,0,.1);
    previous=now;
    elapsed+=dt;
    const angle=Math.min(133,43+elapsed*47);
    source.rotation.set(0,0,-angle*rad);
    source.position.copy(spout).sub(lip.clone().applyQuaternion(source.quaternion));
    const rate=flow(a.kind,(occupiedVolume(a)-amount*(dry?2:1))/a.capacity,angle,dry);
    stream.visible=rate>0 && amount<limit;
    amount=Math.min(limit,amount+dt*rate*Math.min(dry?5:9,b.capacity*.24));
    body.geometry.dispose();
    const fraction=Math.max(0,((dry?a.powder*2:a.liquid)-amount*(dry?2:1))/a.capacity);
    body.visible=fraction>.0001;
    if(body.visible)body.geometry=streamBody(source.userData.glassRadius-.05,source.userData.bottom,
      source.userData.height-.04,(angle-(dry?29:0))*rad,fraction);
    fill.scale.y=amount*(dry?2:1)*target.userData.depth;
    fill.position.y=level+fill.scale.y/2;
    fill.visible=amount>0;
    meter(amount.toFixed(3)+" "+unit);
    if(amount<limit) frame=requestAnimationFrame(tick);
    else {stream.visible=false;meter(amount.toFixed(3)+" "+unit);}
  }
  tick(previous);
  return (cancel=false)=>{
    cancelAnimationFrame(frame);
    upright.visible=true;
    for(const part of [stream,fill,body]){
      part.removeFromParent();part.geometry.dispose();part.material.dispose();
    }
    const dose=Math.floor(amount*1000)/1000;
    if(!cancel && dose)complete(dose,unit);
  };
}

// Intersect the internal cylinder with a level plane in gravity coordinates.
// Integrate circular segments along the axis to conserve the remaining volume.
function streamBody(radius:number,base:number,top:number,angle:number,fraction:number) {
  const sin=Math.sin(angle),cos=Math.cos(angle);
  const mid=(top+base)/2, extent=radius*sin+Math.abs(cos)*(top-base)/2;
  let lo=-extent,hi=extent;
  for(let n=0;n<14;n++){
    const level=(lo+hi)/2;
    let sum=0;
    for(let i=0;i<48;i++){
      const y=base+(top-base)*(i+.5)/48;
      const t=T.MathUtils.clamp(((y-mid)*cos-level)/(radius*sin),-1,1);
      sum+=Math.acos(t)-t*Math.sqrt(1-t*t);
    }
    if(sum/(48*Math.PI)<fraction)lo=level;
    else hi=level;
  }
  const points:T.Vector3[]=[];
  for(let i=0;i<48;i++){
    const phi=2*Math.PI*i/48,x=radius*Math.cos(phi),z=radius*Math.sin(phi);
    const depth=(y:number)=>(y-mid)*cos-x*sin-hi;
    if(depth(base)<=0)points.push(new T.Vector3(x,base,z));
    if(depth(top)<=0)points.push(new T.Vector3(x,top,z));
    if(depth(base)*depth(top)<0)points.push(new T.Vector3(x,mid+(hi+x*sin)/cos,z));
  }
  for(const y of [base,top]){
    const x=((y-mid)*cos-hi)/sin;
    if(Math.abs(x)<radius){
      const z=Math.sqrt(radius*radius-x*x);
      points.push(new T.Vector3(x,y,z),new T.Vector3(x,y,-z));
    }
  }
  return points.length>=4 ? new ConvexGeometry(points) : new T.BufferGeometry();
}
