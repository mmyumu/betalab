import { labSceneWidgetFrameSpecs as frames } from "./lab-scene-config";
import type { ExperimentWorkspaceWidget } from "@/types/workbench";

// The bench hosts two tools per row. Keep its actual drag bounds in sync
// with its visual width, including when a third tool adds a new row.
export const roomFrames = {
  ...frames,
  workbench: { ...frames.workbench, width: 500 },
  lims: { ...frames.lims, width: 304 },
  basket: { ...frames.basket, width: 184 },
  trash: { ...frames.trash, width: 132 },
};

export function roomPlacement(
  widget: ExperimentWorkspaceWidget,
  width: number,
) {
  const { id, anchor, offsetX, offsetY } = widget;
  const frame = frames[id];
  // Factory coordinates belong to the old desktop. User placements take priority.
  if (anchor !== "top-left" || offsetX !== frame.x || offsetY !== frame.y)
    return { id, anchor, offsetX, offsetY };
  const center = Math.round(Math.max(width, 1180) / 2);
  const position = {
    lims: [center - 570, 60],
    workbench: [center - 245, 96],
    basket: [center + 260, 183],
    trash: [center + 456, 198],
  }[id as "lims" | "workbench" | "basket" | "trash"];
  return position
    ? { id, anchor, offsetX: position[0], offsetY: position[1] }
    : { id, anchor, offsetX, offsetY };
}
