import * as T from "three";
import { RoundedBoxGeometry } from "three/examples/jsm/geometries/RoundedBoxGeometry.js";
export const blue = 0x1265b8;
export const white = 0xe9f1fb;
export const ink = 0x264a67;

export function mesh(group: T.Object3D, geometry: T.BufferGeometry, color: number, x: number, y: number, z: number, opacity = 1) {
  const part = new T.Mesh(geometry, new T.MeshStandardMaterial({
    color, roughness: .34, transparent: opacity < 1, opacity,
    depthWrite: opacity === 1,
  }));
  part.position.set(x, y, z);
  group.add(part);
  return part;
}
export function block(group: T.Object3D, color: number, x: number, y: number, z: number, w: number, h: number, d: number, radius = .03) {
  return mesh(group, new RoundedBoxGeometry(w, h, d, 2, radius), color, x, y, z);
}
export function round(group: T.Object3D, color: number, y: number, r: number, h: number, bottom = r, opacity = 1) {
  return mesh(group, new T.CylinderGeometry(r, bottom, h, 40), color, 0, y, 0, opacity);
}
export function ring(group: T.Object3D, color: number, y: number, r: number, thickness: number) {
  const band = mesh(group, new T.TorusGeometry(r, thickness, 8, 48), color, 0, y, 0);
  band.rotation.x = Math.PI / 2;
  return band;
}
export function shadow(parent: T.Object3D, width: number, depth: number) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 96;
  const c = canvas.getContext("2d")!;
  const fade = c.createRadialGradient(48,48,1,48,48,48);
  fade.addColorStop(0,"#123454aa");
  fade.addColorStop(.52,"#12345455");
  fade.addColorStop(1,"#12345400");
  c.fillStyle = fade;
  c.fillRect(0,0,96,96);
  const object = new T.Mesh(new T.PlaneGeometry(width, depth), new T.MeshBasicMaterial({
    map: new T.CanvasTexture(canvas), transparent: true, depthWrite: false,
  }));
  object.rotation.x = -Math.PI / 2;
  object.position.y = .008;
  parent.add(object);
  return object;
}
export function lettering(group: T.Object3D, text: string, w: number, h: number, x: number, y: number, z: number) {
  const canvas = document.createElement("canvas");
  canvas.width = 512;
  canvas.height = 100;
  const c = canvas.getContext("2d")!;
  c.fillStyle = "#f4fbff";
  c.fillRect(0,0,512,100);
  c.fillStyle = "#185790";
  c.font = "bold 70px Arial";
  c.textAlign = "center";
  c.fillText(text,256,70,480);
  const map = new T.CanvasTexture(canvas);
  map.colorSpace = T.SRGBColorSpace;
  map.anisotropy=4;
  const plate = new T.Mesh(new T.PlaneGeometry(w,h), new T.MeshBasicMaterial({ map }));
  plate.position.set(x,y,z);
  group.add(plate);
  return plate;
}

