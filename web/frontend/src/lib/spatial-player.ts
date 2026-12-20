import * as T from "three";
import { bays, bayIndex } from "./spatial-room";

type Controls = {
  draw:()=>void;
  render:()=>void;
  aim:(x:number,y:number)=>void;
  use:(x:number,y:number)=>void;
  release:()=>void;
  drop:()=>void;
  bay:(i:number)=>void;
  locked:(active:boolean)=>void;
};

export function player(canvas:HTMLCanvasElement,camera:T.PerspectiveCamera,controls:Controls) {
  const modal=canvas.closest("dialog")!;
  const keys=new Set<string>();
  const {clamp}=T.MathUtils;
  let frame=0, previous=0, current=2, x=0,z=7,yaw=0,pitch=.36,zoom=1;
  let board:T.Vector3|undefined;
  let drag=false, terminal=false, anim=0;
  let pointerX=0,pointerY=0;
  let transition:{start:number;position:T.Vector3;rotation:T.Quaternion;zoom:number}|undefined;
  const locked=()=>document.pointerLockElement===canvas;
  const active=()=>modal.matches(":modal") && !terminal && !modal.inert && !document.querySelector("dialog.bench-stockroom:modal");
  function refresh() {
    const w=canvas.clientWidth,h=canvas.clientHeight;
    if(!w || !h)return;
    camera.aspect=w/h;
    camera.zoom=terminal?1:zoom;
    if(board){
      camera.zoom=1;
      camera.position.copy(board);
      camera.position.y=.17+Math.max(1.38,1.56/camera.aspect)/Math.tan(camera.fov*Math.PI/360);
      camera.rotation.set(-Math.PI/2,0,0,"YXZ");
    }else if(terminal) {
      // Frame the actual monitor, accounting for the viewport aspect ratio.
      const height=Math.max(1.91/.74,3.17/(.84*camera.aspect));
      camera.position.set(-18.205+height/(2*Math.tan(camera.fov*Math.PI/360)),1.73,7.93);
      camera.rotation.set(0,Math.PI/2,0,"YXZ");
      modal.style.setProperty("--monitor",String(1.91/height*h)+"px");
    } else {
      camera.position.set(x,3.65,z);
      camera.rotation.set(-pitch,yaw,0,"YXZ");
    }
    if(transition){
      const t=T.MathUtils.smoothstep(performance.now()-transition.start,0,320);
      camera.position.lerp(transition.position,1-t);
      camera.quaternion.slerp(transition.rotation,1-t);
      camera.zoom+=(transition.zoom-camera.zoom)*(1-t);
      if(t===1){
        transition=undefined;
        modal.removeAttribute("data-zooming");
      }
    }
    camera.updateProjectionMatrix();
    camera.updateMatrixWorld();
    const next=bayIndex(x,z,yaw);
    if(next!==current){current=next;controls.bay(next);}
    controls.draw();
    if(active()) controls.aim(pointerX,pointerY);
    else controls.render();
  }
  function stop(){
    cancelAnimationFrame(frame);
    if(!transition)cancelAnimationFrame(anim);
    keys.clear();
    drag=false;
    controls.release();
  }
  function unlock(){
    stop();
    if(locked()) document.exitPointerLock();
  }
  function travel(index:number) {
    stop();
    const b=bays[index];
    const start=performance.now(),from={x,z,pitch,yaw};
    const turn=Math.atan2(Math.sin(b.yaw-yaw),Math.cos(b.yaw-yaw));
    const duration=matchMedia("(prefers-reduced-motion: reduce)").matches?0:450;
    zoom=1;
    pointerX=pointerY=0;
    function tick(now:number) {
      const t=duration?T.MathUtils.smoothstep(now-start,0,duration):1;
      x=from.x+(b.x-from.x)*t; z=from.z+(b.z-from.z)*t;
      pitch=from.pitch+(.36-from.pitch)*t; yaw=from.yaw+turn*t;
      refresh();
      if(t<1)anim=requestAnimationFrame(tick);
    }
    tick(start);
  }
  const pressed=(...codes:string[])=>Number(codes.some(c=>keys.has(c)));
  function step(now:number){
    if(!active() || !keys.size){keys.clear();return;}
    const dt=clamp((now-previous)/1000,0,.1);
    previous=now;
    const forward=pressed("w","z","arrowup")-pressed("s","arrowdown");
    const right=pressed("d","arrowright")-pressed("q","a","arrowleft");
    const speed=(pressed("shift")?10:5.7)*dt/Math.max(1,Math.hypot(forward,right));
    x=clamp(x+speed*(right*Math.cos(yaw)-forward*Math.sin(yaw)),-13.35,13.35);
    z=clamp(z-speed*(forward*Math.cos(yaw)+right*Math.sin(yaw)),4.18,17.4);
    refresh();
    frame=requestAnimationFrame(step);
  }
  function keydown(e:KeyboardEvent){
    if(!active() || e.ctrlKey || e.altKey || e.metaKey || e.defaultPrevented ||
      e.target instanceof HTMLInputElement || e.target instanceof HTMLSelectElement)return;
    const k=e.key.toLowerCase();
    if(board && k!=="e" && k!=="r")return;
    if(!e.repeat && /^[1-5]$/.test(k)){travel(Number(k)-1);return;}
    if(k==="e" || k==="r"){
      e.preventDefault();
      if(!e.repeat) {
        if(k==="r") controls.drop();
        else controls.use(board?pointerX:0,board?pointerY:0);
      }
      return;
    }
    if(!["shift","a","q","s","d","w","z","arrowleft","arrowright","arrowup","arrowdown"].includes(k))return;
    e.preventDefault();
    if(e.repeat)return;
    cancelAnimationFrame(anim);
    if(!keys.size){previous=performance.now();frame=requestAnimationFrame(step);}
    keys.add(k);
  }
  function position(e:MouseEvent){
    if(board && locked()){
      if(e.type==="mousemove"){
        pointerX=clamp(pointerX+2*e.movementX/canvas.clientWidth,-1,1);
        pointerY=clamp(pointerY-2*e.movementY/canvas.clientHeight,-1,1);
      }
      return;
    }
    if(locked() || drag){pointerX=pointerY=0;return;}
    const b=canvas.getBoundingClientRect();
    pointerX=2*(e.clientX-b.left)/b.width-1;
    pointerY=1-2*(e.clientY-b.top)/b.height;
  }
  function move(e:MouseEvent){
    if(!active())return;
    position(e);
    if(!board && (locked() || drag)){
      cancelAnimationFrame(anim);
      yaw-=e.movementX*.00235/zoom;
      pitch=clamp(pitch+e.movementY*.00235/zoom,-1.47,1.52);
      refresh();
    } else controls.aim(pointerX,pointerY);
  }
  function down(e:MouseEvent){
    if(!active())return;
    canvas.focus({preventScroll:true});
    if(e.button===2 && !board){drag=true;return;}
    if(e.button!==0)return;
    position(e);
    controls.use(pointerX,pointerY);
  }
  function up(e:MouseEvent){
    if(e.button===2)drag=false;
    if(e.button===0)controls.release();
  }
  function change(){
    stop();
    pointerX=pointerY=0;
    controls.locked(locked());
    refresh();
  }
  function wheel(e:WheelEvent){
    if(!active())return;
    e.preventDefault();
    if(board)return;
    zoom=clamp(zoom*Math.exp(-e.deltaY*.001),1,2.4);
    refresh();
  }
  const events=new AbortController();
  const options={signal:events.signal};
  document.addEventListener("pointerlockchange",change,options);
  window.addEventListener("keydown",keydown,options);
  window.addEventListener("keyup",e=>{
    keys.delete(e.key.toLowerCase());
    if(e.key.toLowerCase()==="e")controls.release();
    if(!keys.size)cancelAnimationFrame(frame);
  },options);
  window.addEventListener("blur",unlock,options);
  canvas.addEventListener("contextmenu",e=>e.preventDefault(),options);
  canvas.addEventListener("mousemove",move,options);
  canvas.addEventListener("mousedown",down,options);
  window.addEventListener("mouseup",up,options);
  canvas.addEventListener("wheel",wheel,{...options,passive:false});
  return {travel,refresh,unlock,reset:()=>travel(current),
    cutting(origin?:T.Vector3){
      stop();
      board=origin;
      pointerX=pointerY=0;
      refresh();
    },
    monitor(open:boolean){
      if(open===terminal)return;
      unlock();
      terminal=open;
      if(open && !matchMedia("(prefers-reduced-motion: reduce)").matches){
        transition={start:performance.now(),position:camera.position.clone(),rotation:camera.quaternion.clone(),zoom:camera.zoom};
        modal.dataset.zooming="true";
        const step=()=>{
          refresh();
          if(transition)anim=requestAnimationFrame(step);
        };
        step();
      }else{
        transition=undefined;
        modal.removeAttribute("data-zooming");
        refresh();
      }
    },
    dispose(){events.abort();transition=undefined;unlock();}
  };
}
