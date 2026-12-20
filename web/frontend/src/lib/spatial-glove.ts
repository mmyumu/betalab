import * as T from "three";
import { mesh } from "./spatial-mesh";

// Left-hand power grip. Coordinates are relative to the axis of the vessel.
export function glovedGrip(radius:number, height:number) {
  const grip=new T.Group();
  const nitrile=0x2189c9;
  const r=radius;
  const center=height*.48;
  const palm=-r-.12;
  const scale=height<1.3?.83:1;
  function pad(x:number,y:number,z:number,a:number,b:number,c:number,angle=0) {
    const part=mesh(grip,new T.SphereGeometry(1,24,16),nitrile,x,center+y*scale,z);
    part.scale.set(a,b*scale,c);
    part.rotation.z=angle;
    part.material.roughness=.54;
  }
  function finger(points:number[][],width:number) {
    const path=new T.CatmullRomCurve3(points.map(([x,y,z])=>new T.Vector3(x,center+y*scale,z)));
    const shape=new T.TubeGeometry(path,24,width,16,false);
    mesh(grip,shape,nitrile,0,0,0).material.roughness=.54;
    const [x,y,z]=points[points.length-1];
    pad(x,y,z,width,width/scale,width);
  }
  pad(palm-.087,-.085,-.04,.314,.53,.39,-.27);
  pad(palm-.18,-.34,.14,.302,.42,.3,-.67);
  for(let i=0;i<4;i++) {
    const y=.32-i*.204;
    const reach=1-i*.083;
    const width=(.103-i*.004)*scale;
    const arc=r+width*.93;
    const path=[[palm-.17,y-.097,-.04]];
    for(let j=0;j<=8;j++) {
      const a=Math.PI+(j/8)*Math.min(3.63,1.66*reach/arc);
      path.push([arc*Math.cos(a),y-.027*(j/8)**2,arc*Math.sin(a)]);
    }
    finger(path,width);
  }
  pad(palm-.08,-.126,.31,.22,.38,.204,.65);
  finger([[palm-.16,-.21,.29],[palm+.02,.029,r*.73+.143],
    [-r*.69,.228,r*.89+.103],[-r*.29,.302,r+.118],[.04,.341,r+.108]],.134*scale);
  const direction=new T.Vector3(-.69,-.55,.47).normalize();
  const wrist=new T.Vector3(palm-.22,center-.34*scale,.16);
  function sleeve(distance:number,length:number,top:number,bottom:number,color:number) {
    const pos=wrist.clone().addScaledVector(direction,distance);
    const part=mesh(grip,new T.CylinderGeometry(top,bottom,length,36),color,pos.x,pos.y,pos.z);
    part.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),direction);
  }
  sleeve(.33,.75,.32,.282,nitrile);
  for(let i=0;i<3;i++) sleeve(.51+i*.059,.042,.328,.318,0x378fca);
  sleeve(.752,.155,.38,.352,0xb5cddc);
  sleeve(1.86,2.13,.53,.394,0xf1f6fc);
  return grip;
}
