import { describe, expect, it } from "vitest";
import { crossing, layout, type Stroke } from "./spatial-cutting";

const apple={x:0,z:0,radius:1};
function slice(points:number[][]) {
  const stroke:Stroke={};
  let start={x:points[0][0],z:points[0][1]};
  for(const [x,z] of points.slice(1)){
    const value=crossing(start,{x,z},apple,stroke);
    if(value!==undefined)return value;
    start={x,z};
  }
}
describe("fruit cutting",()=>{
  it("measures the center crossing in either direction, including a fast pass",()=>{
    expect(slice([[-2,0],[2,0]])).toBe(0);
    expect(slice([[2,.5],[.5,.5],[-.5,.5],[-1,.5]])).toBeCloseTo(.5);
  });
  it("ignores a click, an incomplete stroke, a reversal and a detour",()=>{
    expect(slice([[0,0],[0,0]])).toBeUndefined();
    expect(slice([[-2,0],[.5,0]])).toBeUndefined();
    expect(slice([[-2,0],[.1,0],[-.1,0],[2,0]])).toBeUndefined();
    expect(slice([[-2,0],[-.5,0],[0,2],[.5,0],[2,0]])).toBeUndefined();
  });
  it("lays out the entire received lot without overlap",()=>{
    for(const n of [1,8,10,12,17,21,30]){
      const cells=layout(n);
      expect(cells).toHaveLength(n);
      for(const a of cells){
        for(const b of cells){
          if(a!==b)expect(Math.hypot(a.x-b.x,a.z-b.z)).toBeGreaterThan(a.radius+b.radius);
        }
      }
    }
  });
});
