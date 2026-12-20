import { cuttingBoard } from "./spatial-cutting";
import * as T from "three";
import { sampleStation } from "./spatial-sample";
import { mesh } from "./spatial-mesh";
import { block,round,shadow,ring,lettering,ink,white,blue } from "./spatial-mesh";
import type { Experiment } from "@/types/experiment";
import type { ExperimentWorkspaceWidgetId as Device } from "@/types/workbench";

const teal=0x087f85, steel=0x89a6b6, black=0x132d40;
export function equipment(scene:T.Scene,fr:boolean) {
  const devices:T.Group[]=[];
  const updates: Array<(e:Experiment)=>void>=[];
  let holding:string|undefined;
  let netMass:number|null|undefined;
  function unit(id:Device,x:number,z:number,width:number,depth:number) {
    const group=new T.Group();
    if(Math.abs(x)>17) {
      const side=Math.sign(x);
      group.rotation.y=-side*Math.PI/2;
      group.position.set(side*(17.5-z),0,11+side*(x-side*23));
    } else group.position.set(x,0,z);
    group.userData.device=id;
    scene.add(group);
    devices.push(group);
    shadow(group,width*1.65,depth*1.55);
    return group;
  }
  function display(parent:T.Group,x:number,y:number,z:number,w:number,h:number,text:string) {
    block(parent,black,x,y,z,w,h,.06,.025);
    const plate=lettering(parent,text,w*.89,h*.73,x,y,z+.035);
    const map=plate.material.map!;
    const c=(map.image as HTMLCanvasElement).getContext("2d")!;
    let last="";
    function draw(value:string) {
      if(last===value) return;
      last=value;
      c.fillStyle="#082338"; c.fillRect(0,0,512,100);
      c.fillStyle="#71f6dc"; c.font="bold 72px monospace"; c.fillText(value,256,77,490);
      map.needsUpdate=true;
    }
    draw(text);
    return draw;
  }
  function sample(group:T.Group,x:number,y:number,z:number) {
    const bag=new T.Group();
    bag.position.set(x,y,z);
    group.add(bag);
    block(bag,0xe6f4f3,0,.54,0,1.02,1.08,.32,.11);
    block(bag,teal,0,.94,0,1.04,.073,.34);
    block(bag,0xacc5ca,0,.43,.16,.79,.53,.016);
    for(const dx of [-.22,0,.22]) round(bag,0xbb553b,.45,.144,.27).position.set(dx,.43,.18);
    lettering(bag,"LOT",.52,.17,0,.73,.175);
    return bag;
  }
  const tote=unit("basket",-26.4,-.17,2.4,1.66);
  block(tote,blue,0,.1,0,2.34,.19,1.57);
  for(const x of [-1.12,1.12]) block(tote,white,x,.47,0,.11,.85,1.62);
  for(const z of [-.78,.78]) {
    block(tote,white,0,.45,z,2.34,.81,.1);
    block(tote,blue,0,.85,z,2.44,.13,.16);
    block(tote,ink,0,.61,z*1.08,.76,.14,.026);
  }
  const intake=sample(tote,0,.29,-.1);
  intake.userData.transfer="bag";
  const count=display(tote,0,.32,.85,1.3,.28,"LOT");
  updates.push(e=>{
    const n=e.basketTools.length+e.workspace.produceBasketLots.length;
    intake.visible=e.basketTools.some(t=>t.toolType==="sample_bag");
    count("LOT   "+Math.max(0,n-Number(holding==="bag")));
  });

  function balance(id:"gross_balance"|"analytical_balance",x:number) {
    const analytical=id==="analytical_balance";
    const g=unit(id,x,.2,2.54,2.12);
    block(g,ink,0,.15,0,2.4,.28,2.02,.1);
    block(g,white,0,.38,0,2.48,.46,2.09,.12);
    if(analytical) {
      for(const dx of [-.88,.88]) {
        for(const z of [-.94,.5]) block(g,steel,dx,1.44,z,.055,1.69,.06);
        block(g,0xb6e5f7,dx,1.43,-.22,.017,1.65,1.42).material.transparent=true;
        const side=g.children.at(-1) as T.Mesh<T.BoxGeometry,T.MeshStandardMaterial>;
        side.material.opacity=.29;
      }
      block(g,white,0,2.31,-.23,1.91,.1,1.63);
      block(g,steel,0,1.46,-.94,1.72,1.68,.04);
      round(g,steel,.71,.65,.16).position.z=-.22;
    } else block(g,steel,0,.7,-.12,2.36,.18,1.72,.055);
    const read=display(g,-.15,.42,1.055,1.42,.34,"0.00 g");
    const tare=block(g,teal,.81,.42,1.06,.31,.23,.09);
    if(analytical)tare.userData.control="tare";
    const bag=sample(g,0,.79,-.08);
    if(!analytical) bag.userData.transfer="weighed";
    const tag=lettering(bag,"LIMS",.71,.265,0,.467,.36);
    const tube=round(g,0x9acae3,1.29,.21,1);
    const cap=round(g,blue,1.84,.23,.13);
    tube.userData.control=cap.userData.control="take";
    updates.push(e=>{
      const w=e.workspace.widgets.find(v=>v.id===id);
      bag.visible=holding!=="weighed" && !analytical && !!(w?.tool || w?.produceLots?.length);
      tag.visible=e.limsReception.status==="received" && !!w?.tool?.labels?.length;
      tube.visible=analytical && !!w?.tool;
      cap.visible=tube.visible && !!w?.tool?.isSealed;
      read(analytical ? (netMass==null ? "—" : netMass.toFixed(3)+" g")
        : (bag.visible && e.limsReception.measuredGrossMassG!=null ? e.limsReception.measuredGrossMassG.toFixed(1)+" g" : "0.0 g"));
    });
  }
  balance("gross_balance",-23.35);
  balance("analytical_balance",-10.72);

  function terminal(id:"lims"|"instrument",x:number) {
    const pc=unit(id,x,-.58,3.4,2.8);
    block(pc,ink,0,.08,-.42,1.58,.13,1.01);
    block(pc,steel,0,.68,-.46,.36,1.16,.22);
    block(pc,black,0,1.73,-.32,3.48,2.21,.18,.09);
    block(pc,0x0b435d,0,1.73,-.215,3.17,1.91,.025);
    lettering(pc,id==="lims"?"LIMS":"LC–MS/MS",1.24,.28,-.79,2.43,-.19);
    const info=display(pc,0,1.93,-.175,2.76,.49,"—");
    for(let i=0;i<4;i++) {
      block(pc,0x87b5c5,-.87,1.49-i*.164,-.18,.92,.059,.02);
      block(pc,i%2?teal:0x4092bf,.39,1.49-i*.164,-.18,1.32-i*.19,.074,.025);
    }
    block(pc,ink,0,.085,1.33,2.11,.13,.745);
    for(let row=0;row<4;row++) for(let i=0;i<13;i++)
      block(pc,steel,(i-6)*.153,.163,1.08+row*.16,.131,.042,.131,.008);
    block(pc,white,1.41,.108,1.34,.38,.2,.61,.09);
    if(id==="lims") {
      const screen=lettering(pc,"",3.17,1.91,0,1.73,-.125);
      const texture=screen.material.map!;
      const surface=texture.image as HTMLCanvasElement;
      surface.width=960; surface.height=580;
      const ctx=surface.getContext("2d")!;
      const line=(str:string,x:number,y:number,color:string,size=36)=>{
        ctx.fillStyle=color;ctx.font="600 "+size+"px Arial";ctx.fillText(str,x,y,840);
      };
      updates.push(e=>{
        const r=e.limsReception;
        ctx.fillStyle="#edf5fa";ctx.fillRect(0,0,960,580);
        ctx.fillStyle="#123554";ctx.fillRect(0,0,960,105);
        line("LIMS   /   "+(fr?"Réception":"Reception"),50,69,"#96fbe4",46);
        line(r.labSampleCode || (fr?"Nouveau dossier":"New record"),50,194,"#134478",52);
        line(r.orchardName || "—",52,251,"#567383");
        line(fr?"Masse brute":"Gross weight",52,370,"#185790");
        line(r.measuredGrossMassG==null?"—":r.measuredGrossMassG.toFixed(1)+" g",52,475,"#087f85",78);
        texture.needsUpdate=true;
      });
      block(pc,white,2.56,.54,.29,1.26,1.07,1.41,.11);
      block(pc,ink,2.56,.88,.29,1.28,.25,1.43);
      block(pc,black,2.56,.6,1,.97,.113,.055);
      const ticket=lettering(pc,"▌▌▏▌▌▏▌",.79,.49,2.56,.389,1.063);
      ticket.userData.transfer="ticket";
      updates.push(e=>{
        ticket.visible=!!e.limsReception.printedLabelTicket;
        info(e.limsReception.labSampleCode || (fr?"Réception":"Reception"));
      });
    } else updates.push(e=>{
      const runs=e.workspace.widgets.find(v=>v.id==="instrument")?.sequenceRuns;
      const run=runs?.at(-1);
      info(run ? Math.round(100*run.elapsedS/Math.max(1,run.totalDurationS))+" %" : "READY");
    });
  }
  terminal("lims",-19.93);
  terminal("instrument",26.35);

  const grinder=unit("grinder",-14.48,0,3.05,2.58);
  block(grinder,ink,0,.25,0,2.95,.49,2.44,.14);
  block(grinder,white,0,.72,0,3.02,.88,2.51,.13);
  round(grinder,steel,1.78,1.12,1.42,.89);
  round(grinder,ink,2.56,1.17,.23);
  round(grinder,teal,2.72,.78,.13);
  block(grinder,black,0,2.9,0,1,.23,.34,.1);
  const grind=display(grinder,-.3,.78,1.26,1.69,.46,"CRYO");
  block(grinder,0xc65843,.94,.78,1.28,.34,.35,.13,.06).userData.control="start";
  updates.push(e=>{
    const w=e.workspace.widgets.find(v=>v.id==="grinder");
    grind(w?.grinderRunRemainingMs ? Math.ceil(w.grinderRunRemainingMs/1000)+" s" : w?.produceLots?.length?"LOT":"CRYO");
  });
  const board=unit("workbench",-7.68,.17,2.65,2.18);
  block(board,white,0,.084,0,2.67,.16,2.03,.076);
  block(board,teal,-1.13,.16,0,.091,.028,.75);
  lettering(board,fr?"DÉCOUPE":"CUT",.94,.18,0,.172,.837).rotation.x=-Math.PI/2;

  const surface=unit("workbench",-9.08,1.88,1.45,.84);
  surface.userData.board=true;
  board.userData.board=true;
  const stack=sample(surface,0,.05,0);
  const cutting=cuttingBoard(board);
  const handful=new T.Group();stack.add(handful);
  for(const dx of [-.25,.04,.26]){
    mesh(handful,new T.SphereGeometry(.19,20,14),0xc24432,dx,1.01,dx*.32);
  }

  const knife= new T.Group(); board.add(knife);
  block(knife,steel,-.37,.212,.72,1.04,.061,.23);
  block(knife,ink,.5,.241,.72,.72,.13,.16);
  updates.push(e=>{
    const {bag,fruit}=sampleStation(e);
    surface.visible=!!bag;
    handful.visible=!!bag && !bag.tool?.isSealed;
    handful.userData.transfer="unpack";
    stack.userData.transfer=bag?.tool?.isSealed?"unseal":"unpack";
    stack.scale.y=bag?.tool?.isSealed?1:.8;
    cutting.sync(e.id,fruit);
    knife.userData.transfer="slice";
  });
  const waste=unit("trash",4.56,-.11,1.24,1.22);
  round(waste,ink,.081,.68,.155);
  round(waste,white,.78,.71,1.35,.61);
  round(waste,ink,1.46,.748,.149);
  round(waste,black,1.54,.665,.035);
  const lid=new T.Group(); waste.add(lid);lid.position.set(0,1.55,-.67);
  round(lid,blue,.057,.755,.135).position.z=.67;
  block(lid,ink,0,.165,.67,.55,.102,.136);
  lettering(waste,fr?"DÉCHETS":"WASTE",.92,.29,0,.87,.71);
  const discarded=display(waste,0,.49,.68,.48,.22,"0");
  updates.push(e=>discarded(String(e.trash.children.length+e.trash.produceLots.length+e.trash.sampleLabels.length+e.workspace.widgets.filter(v=>v.isTrashed).length)));
  const bath=unit("ice_bath",8.84,-.15,2.62,2.2);
  block(bath,teal,0,.43,0,2.53,.85,2.17,.08);
  block(bath,white,0,.84,0,2.64,.18,2.26,.08);
  block(bath,0x6bbad4,0,.925,0,2.39,.06,2.03);
  for(let i=0;i<18;i++) {
    const ice=block(bath,0xd4f2ff,(i%6-2.5)*.37,1.01,(Math.floor(i/6)-1)*.59,.32,.24,.42,.06);
    ice.rotation.y=i*.91;
  }
  lettering(bath,"ICE",1,.27,0,.455,1.094);
  const vortex=unit("vortex",11.87,0,1.77,1.74);
  block(vortex,ink,0,.106,0,1.74,.19,1.66,.08);
  block(vortex,white,0,.54,0,1.8,.76,1.72,.17);
  round(vortex,teal,1.04,.57,.29);
  round(vortex,black,1.28,.6,.26,.4);
  ring(vortex,0x52667b,1.417,.42,.065);
  const dial=round(vortex,ink,.49,.22,.21);dial.position.z=.86;dial.rotation.x=Math.PI/2;
  dial.userData.control="start";
  const mixing=display(vortex,-.49,.51,.875,.62,.27,"—");
  const spin=unit("centrifuge",15.13,-.09,3.25,2.95);
  block(spin,ink,0,.19,0,3.17,.36,2.9,.13);
  block(spin,white,0,.88,0,3.36,1.42,2.99,.23);
  block(spin,blue,0,1.63,0,3.31,.24,2.92,.11);
  round(spin,ink,1.77,1.29,.1);
  round(spin,0x456682,1.837,1.16,.067);
  for(let i=0;i<12;i++){
    const a=i*Math.PI/6;
    const well=round(spin,black,1.88,.138,.042);
    well.position.x=Math.cos(a)*.89;
    well.position.z=Math.sin(a)*.89;
  }
  const rpm=display(spin,0,.91,1.51,2.02,.55,"RPM");
  block(spin,teal,1.28,.91,1.53,.32,.34,.11,.06).userData.control="start";
  for(const g of [bath,vortex,spin]) {
    const id=g.userData.device;
    const y=g===bath?1.27:g===spin?1.92:1.75;
    const tube=round(g,0x9ac4e1,y,.171,.8);
    const cap=round(g,blue,y+.47,.19,.15);
    tube.userData.control=cap.userData.control="take";
    updates.push(e=>{
      const w=e.workspace.widgets.find(v=>v.id===id);
      tube.visible=!!w?.tool;
      cap.visible=!!w?.tool?.isSealed;
      if(g===vortex)mixing(w?.vortexRunRemainingMs? Math.ceil(w.vortexRunRemainingMs/1000)+" s":w?.tool?"OK":"—");
      if(g===spin) rpm(w?.centrifugeRunRemainingMs? Math.ceil(w.centrifugeRunRemainingMs/1000)+" s":(w?.centrifugeSpeedRpm??0)+" RPM");
    });
  }

  const rack=unit("rack",19.1,.19,2.37,1.78);
  block(rack,blue,0,.26,0,2.36,.52,1.78);
  lettering(rack,"AUTOSAMPLER",1.78,.25,0,.27,.898);
  const wells = new T.Group();rack.add(wells);
  let wellCount=0;
  updates.push(e=>{
    const cols=Math.ceil(Math.sqrt(e.rack.slots.length*1.3));
    const rows=Math.ceil(e.rack.slots.length/cols);
    if(!wellCount) e.rack.slots.forEach((_,i)=>{
      const x=((i%cols)+.5-cols/2)*2.22/cols,z=(Math.floor(i/cols)+.5-rows/2)*1.72/rows;
      const r=Math.min(.194,.91/cols,.72/rows);
      round(rack,ink,.532,r,.03).position.set(x,.532,z);
      const vial=new T.Group();wells.add(vial);vial.position.set(x,.535,z);
      round(vial,0x93c5db,.251,r*.91,.502);
      round(vial,teal,.56,r,.115);
      wellCount++;
    });
    wells.children.forEach((v,i)=>{
      v.visible=e.rack.state==="available" && !!e.rack.slots[i]?.tool;
      v.children[1].visible=!!e.rack.slots[i]?.tool?.isSealed;
    });
  });
  const ms=unit("instrument",22.48,-.32,3.68,2.62);
  for(let i=0;i<2;i++) {
    const x=i? .93:-.93;
    block(ms,ink,x,.118,0,1.77,.23,2.48);
    block(ms,white,x,1.68,0,1.79,3.12,2.49,.083);
    block(ms,ink,x,2.99,1.26,1.74,.36,.076);
    lettering(ms,i?"MS/MS":"LC",1.12,.211,x,3,1.31);
    if(i) {
      block(ms,teal,x+.52,1.56,1.25,.097,2.33,.056);
      for(let j=0;j<10;j++)block(ms,steel,x-.18,.48+j*.073,1.26,.78,.027,.02);
    } else for(let j=0;j<3;j++) {
      block(ms,steel,x,.64+j*.846,1.246,1.69,.8,.05);
      block(ms,ink,x,.78+j*.846,1.29,1.14,.11,.057);
      block(ms,0x28cda8,x+.53,.47+j*.846,1.29,.14,.072,.062);
    }
  }
  return {devices,handful,board,knife,cutting,sync:(e:Experiment,net?:number|null,held?:string)=>{
    netMass=net;
    holding=held;
    updates.forEach(update=>update(e));
  },lid};
}
