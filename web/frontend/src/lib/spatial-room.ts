import type { ExperimentWorkspaceWidgetId as Device } from "@/types/workbench";

export const bays = [
  { x:-10,z:11,yaw:Math.PI/2, name:["Reception","Réception"], devices:["basket","gross_balance","lims"] },
  { x:-12,z:7,yaw:0, name:["Preparation","Préparation"], devices:["grinder","analytical_balance"] },
  { x:0,z:7,yaw:0, name:["Bench","Paillasse"], devices:["workbench","trash"] },
  { x:12,z:7,yaw:0, name:["Extraction","Extraction"], devices:["ice_bath","vortex","centrifuge"] },
  { x:10,z:11,yaw:-Math.PI/2, name:["Analysis","Analyse"], devices:["rack","instrument"] },
] as const;

export const stationNames: Record<Device, [string,string]> = {
  basket:["Sample intake","Bac de réception"], gross_balance:["Gross balance","Balance de réception"],
  lims:["LIMS","LIMS"], grinder:["Cryogenic grinder","Broyeur cryogénique"],
  analytical_balance:["Analytical balance","Balance analytique"], workbench:["Sample preparation","Préparation des échantillons"],
  trash:["Waste","Déchets"], ice_bath:["Ice bath","Bain de glace"], vortex:["Vortex","Vortex"],
  centrifuge:["Centrifuge","Centrifugeuse"], rack:["Autosampler rack","Portoir d’injection"], instrument:["LC-MS/MS","LC-MS/MS"],
};

export function bayIndex(x:number,z:number,yaw:number) {
  function score(b:typeof bays[number]) {
    return Math.hypot(x-b.x,z-b.z)-4*Math.cos(yaw-b.yaw);
  }
  return bays.reduce((best,b,i)=>score(b)<score(bays[best])?i:best,2);
}

export function pairedDevices(id: Device): Device[] {
  switch(id) {
    case "basket": return ["basket","gross_balance","workbench"];
    case "gross_balance": return ["gross_balance","basket","workbench"];
    case "lims": return ["lims","gross_balance","workbench"];
    case "rack": return ["rack","instrument","workbench"];
    case "instrument": return ["instrument","rack","workbench"];
    case "workbench": return ["workbench","trash"];
    default: return [id,"workbench"];
  }
}
