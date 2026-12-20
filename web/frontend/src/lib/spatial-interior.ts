import * as T from "three";
import { block, lettering, white } from "./spatial-mesh";
import { bays } from "./spatial-room";

// The front counter is at z=0. Both returns start just beyond its edge.
export function interior(scene:T.Scene,fr:boolean) {
  function slab(parent:T.Object3D,color:number,x:number,y:number,z:number,w:number,h:number,d:number) {
    const part=new T.Mesh(new T.BoxGeometry(w,h,d),new T.MeshStandardMaterial({color}));
    part.position.set(x,y,z);
    parent.add(part);
    return part;
  }
  slab(scene,0xacc5d4,0,-2.56,7,44,.12,24);
  for(let i=-5;i<=5;i++) for(let j=0;j<6;j++)
    slab(scene,0xd3e0e6,i*4,-2.51,j*4-2,3.98,.05,3.98);
  slab(scene,white,0,8.5,7,44,.2,24);
  for(const x of [-12,0,12]) for(const z of [1,9,16])
    slab(scene,white,x,8.35,z,6,.12,1.3).material.emissive.set(0xffffff);
  slab(scene,0xb6cfdf,0,3,18.55,44,12,.2);
  for(let i=-3;i<=3;i++) {
    const x=i*5.7;
    slab(scene,white,x,3,18.38,5.6,6,.15);
    slab(scene,0xaed8ec,x,3,18.25,5.32,5.7,.12).material.emissive.set(0x304350);
    slab(scene,white,x,2,18.13,5.36,.1,.13);
  }
  function counter(x:number,z:number,yaw:number,width:number,sections:number[]) {
    const g=new T.Group();
    g.position.set(x,0,z);
    g.rotation.y=yaw;
    scene.add(g);
    slab(g,0xd0e2ed,0,3,-4.55,width+2,12,.25);
    slab(g,0x618398,0,-1.34,.1,width,2.25,6.52);
    const n=Math.round(width/2.75),step=width/n;
    for(let i=0;i<n;i++) {
      const dx=(i+.5)*step-width/2;
      slab(g,white,dx,-1.23,.1,step-.035,2.1,6.6);
      slab(g,0x6a91ae,dx,-.62,3.47,.84,.075,.11);
      slab(g,0x9eb7c9,dx,-.9,3.41,step-.04,.016,.02);
    }
    block(g,0xb9ccdd,0,-.17,0,width,.32,7.36,.1);
    slab(g,0x1463a8,0,-.23,3.68,width,.08,.04);
    slab(g,0xe1ecf3,0,-.042,0,width,.084,7.28);
    slab(g,0x86a8bd,0,.2,-3.56,width,.4,.14);
    slab(g,0x739bb6,0,3.14,-4.36,width,.036,.03);
    slab(g,white,0,5.15,-3.86,width,.19,1.1);
    slab(g,white,0,5.04,-3.4,width,.06,.14).material.emissive.setHex(0xe4f6ff);
    for(const i of sections){
      const offset=sections.length===1?0:bays[i].x;
      lettering(g,"0"+(i+1)+"   /   "+bays[i].name[fr?1:0].toUpperCase(),5.3,.88,offset,4,-3.18);
    }
  }
  counter(0,0,0,42,[1,2,3]);
  counter(-17.5,11,Math.PI/2,14.64,[0]);
  counter(17.5,11,-Math.PI/2,14.64,[4]);
}
