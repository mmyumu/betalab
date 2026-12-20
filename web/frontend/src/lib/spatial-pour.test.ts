import { describe,expect,it } from "vitest";
import { pourLimit } from "./spatial-pour";
import { kit } from "./studio";

describe("3D pouring",()=>{
  const [water,tube,powder,vial]=kit;
  it("bounds a transfer by both the source and the receiver",()=>{
    expect(pourLimit(water,tube)).toBe(32);
    expect(pourLimit(water,{...vial,liquid:1.75})).toBe(.25);
    expect(pourLimit(water,{...vial,liquid:2})).toBe(0);
    expect(pourLimit(tube,vial)).toBe(0);
  });
  it("accounts for the powder volume and existing solids",()=>{
    expect(pourLimit(powder,{...tube,liquid:30,powder:2,pellet:1})).toBe(7.5);
    expect(pourLimit({...powder,powder:.125},tube)).toBe(.125);
  });
});
