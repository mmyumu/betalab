import type { Experiment } from "@/types/experiment";
import { addWorkbenchSlot, applyPrintedLimsLabelToGrossBalanceBag, cutWorkbenchProduceLot, moveObject, openWorkbenchTool } from "./api";

export type Transfer = "bag" | "ticket" | "weighed" | "unseal" | "unpack" | "slice" | "grind";

export function sampleStation(exp: Experiment) {
  const slots = exp.workbench.slots;
  const bag = slots.find(s => s.tool?.toolType === "sample_bag" && s.tool.produceLots?.length);
  const board = slots.find(s => s.tool?.toolType === "cutting_board" && s.tool.produceLots?.length);
  const fruit = board?.tool?.produceLots?.[0];
  return { bag, board, fruit };
}

export async function manipulateSample(current:Experiment, action:Transfer, update:(next:Experiment)=>void, fr:boolean) {
  const balance = current.workspace.widgets.find(w=>w.id==="gross_balance");
  const {bag,board,fruit}=sampleStation(current);
  async function freeSlot() {
    const empty=()=>current.workbench.slots.find(s=>!s.tool && !s.surfaceProduceLots?.length);
    if (!empty()) {
      current=await addWorkbenchSlot(current.id);
      update(current);
    }
    const slot=empty();
    if(!slot) throw new Error(fr?"Poste occupé.":"No empty station.");
    return slot;
  }
  switch(action) {
    case "ticket":
      return applyPrintedLimsLabelToGrossBalanceBag(current.id);
    case "bag": {
      const incoming=current.basketTools.find(t=>t.toolType==="sample_bag");
      if(!incoming || balance?.tool) throw new Error(fr?"Vérifie le bac et le plateau.":"Check the tote and weighing plate.");
      return moveObject(current.id,{entity:{kind:"tool",id:incoming.id},source:{kind:"basket",id:incoming.id},destination:{kind:"gross_balance",id:"gross_balance"}});
    }
    case "weighed": {
      if(!balance?.tool) break;
      const slot=await freeSlot();
      return moveObject(current.id,{entity:{kind:"tool",id:balance.tool.id},source:{kind:"gross_balance",id:"gross_balance"},destination:{kind:"workbench_slot",id:slot.id}});
    }
    case "unseal":
      if(bag) return openWorkbenchTool(current.id,{slot_id:bag.id});
      break;
    case "unpack": {
      const lot=bag?.tool?.produceLots?.[0];
      if(!bag || !lot) break;
      if(fruit) throw new Error(fr?"Libère la planche avant de sortir le lot suivant.":"Clear the board before unpacking another lot.");
      let target=current.workbench.slots.find(s=>s.tool?.toolType==="cutting_board" && !s.tool.produceLots?.length);
      if(!target) {
        target=await freeSlot();
        const key="cutting_board_hdpe";
        current=await moveObject(current.id,{entity:{kind:"tool",id:key},source:{kind:"palette",id:key},destination:{kind:"workbench_slot",id:target.id}});
        update(current);
      }
      return moveObject(current.id,{entity:{kind:"produce_lot",id:lot.id},source:{kind:"workbench",id:bag.id},destination:{kind:"workbench_tool",id:target.id}});
    }
    case "slice":
      if(board && fruit) return cutWorkbenchProduceLot(current.id,{slot_id:board.id,produce_lot_id:fruit.id});
      break;
    case "grind":
      if(board && fruit) return moveObject(current.id,{entity:{kind:"produce_lot",id:fruit.id},source:{kind:"workbench",id:board.id},destination:{kind:"workspace_widget",id:"grinder"}});
  }
  throw new Error(fr?"Vérifie l’emplacement de l’échantillon.":"Check the sample position.");
}
