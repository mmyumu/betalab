import { expect as baseExpect, test, type Page } from "@playwright/test";

// The room is rendered in WebGL, which CI runners draw in software: a pointer
// move that redraws the scene can take a second there. Each walkthrough gets
// the time a slow frame rate needs, not the budget of a 2D page.
test.describe.configure({ timeout: 240_000 });
const expect = baseExpect.configure({ timeout: 15_000 });

async function enter(page: Page) {
  await page.setViewportSize({width:1280,height:800});
  await page.emulateMedia({ reducedMotion:"reduce" });
  await page.goto("/");
  await page.getByRole("button",{name:"New experiment"}).click();
  await page.getByTestId("spatial").click();
  await expect(page.locator("dialog.spatial-bench[open]")).toBeVisible();
}

async function pick(page:Page,x:number,y:number,name:string) {
  await page.mouse.move(x,y);
  await expect(page.locator(".spatial-hint")).toContainText(name);
  await page.mouse.click(x,y);
  await expect(page.locator(".spatial-bench footer [role=status]")).not.toHaveText("Saving…");
}

// Under pointer lock, headless Chromium reports a synthetic mouse move as the
// absolute position and then as the same movement back, and sends such moves
// of its own around the lock, so the view turns at random. Drop the browser's
// moves while the pointer is locked and hand the canvas the movement a real
// mouse would report instead.
async function lockedLook(page:Page) {
  await page.evaluate(()=>window.addEventListener("mousemove",event=>{
    if(event.isTrusted && document.pointerLockElement)event.stopImmediatePropagation();
  },{capture:true}));
}

async function look(page:Page,movementX:number,movementY:number) {
  await page.locator("dialog.spatial-bench canvas").evaluate((canvas,[x,y])=>
    canvas.dispatchEvent(new MouseEvent("mousemove",{movementX:x,movementY:y,bubbles:true})),[movementX,movementY]);
}

test("weigh the incoming bag, register it on the computer and apply the printed label",async({page})=>{
  await enter(page);
  await page.keyboard.press("1");
  await expect(page.getByTestId("bay-0")).toHaveAttribute("aria-pressed","true");
  await pick(page,331,374,"Take sample bag");
  await expect(page.getByTestId("gross-balance-staged-item")).not.toBeAttached();
  await page.mouse.click(911,300);
  await expect(page.locator("footer [role=status]")).toContainText("Weighing plate");
  await pick(page,610,407,"Place here");
  await expect(page.getByTestId("gross-balance-staged-item")).toBeAttached();
  await expect(page.locator("footer [role=status]")).toContainText("Net = gross − bag tare");
  await pick(page,903,321,"LIMS");
  await page.getByLabel("Orchard / producer").fill("Verger des Prés");
  await page.locator('input[type="date"]').fill("2026-03-29");
  await page.getByLabel("Declared mass from bag label (g)").fill("2500");
  await page.getByLabel("Sample mass (g)").fill("10");
  await page.getByRole("button",{name:"Create LIMS record"}).click();
  await page.getByRole("button",{name:"Print label"}).click();
  await expect(page.getByTestId("lims-printed-ticket")).toBeVisible();
  await page.getByTestId("return-room").click();
  await pick(page,1181,449,"Take the label");
  await pick(page,601,364,"Place here");
  await expect(page.getByTestId("gross-balance-staged-item")).toContainText(/APP-/);
  await pick(page,601,364,"Lift sample bag");
  await page.getByTestId("bay-1").click();
  await pick(page,1030,474,"Place here");
  await expect(page.getByTestId("bench-slot-station_1")).toContainText("Sealed sampling bag");
  await pick(page,980,510,"Open the sample bag");
  await pick(page,980,510,"Take the fruit");
  await pick(page,1095,468,"Place here");
  await pick(page,1150,510,"Pick up the knife");
  const cuts=page.getByTestId("cut-progress");
  await expect(cuts).toBeVisible();
  const count=Number(await cuts.getAttribute("data-count"));
  const columns=Math.ceil(Math.sqrt(count*1.35));
  const rows=Math.ceil(count/columns);
  const radius=Math.min(.44*2.2/columns,.4*1.48/rows,.23);
  const y=(i:number)=>400+400/(1.38-radius*Math.tan(57*Math.PI/360))*((i-(rows-1)/2)*1.48/rows-.16);
  await page.mouse.click(640,y(0));
  await expect(cuts).toHaveAttribute("data-done","0");
  for(let i=0;i<rows;i++){
    await page.mouse.move(290,y(i));
    await page.mouse.down();
    await page.mouse.move(985,y(i),{steps:6});
    await page.mouse.up();
    if(i===0){
      await expect(cuts).toHaveAttribute("data-done",String(columns));
      await page.keyboard.press("r");
      await pick(page,1150,510,"Pick up the knife");
      await expect(cuts).toHaveAttribute("data-done",String(columns));
    }
  }
  await expect(cuts).not.toBeVisible();
  await expect(page.locator(".spatial-bench footer [role=status]")).toContainText("Keep all pieces");
  // Aim at the first fruit, whose location varies with the size of the lot.
  const dx=4.32-(columns-1)*1.1/columns;
  const dz=7-.17+.16+(rows-1)*.74/rows;
  const dy=3.65-.17-radius;
  const scale=400/Math.tan(57*Math.PI/360)/(dz*Math.cos(.36)+dy*Math.sin(.36));
  await pick(page,640+scale*dx,400+scale*(dy*Math.cos(.36)-dz*Math.sin(.36)),"Take the pieces");
  await pick(page,350,330,"Place here");
  await expect(page.locator('[data-testid^="grinder-produce-"]').first()).toBeAttached();
  await pick(page,370,370,"grinder");
  await expect(page.locator("dialog.instrument-view")).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(page.getByTestId("bench-slot-station_1")).toBeVisible();
});

test("carry a tube to the vortex, unload it and discard it in the waste bin",async({page})=>{
  await enter(page);
  await pick(page,566,278,"Ultrapure water");
  await expect(page.locator(".lab-glass")).toHaveCount(1);
  await page.getByTestId("bay-3").click();
  await pick(page,650,470,"Place · Vortex");
  await expect(page.getByTestId("vortex-staged-item")).toBeAttached();
  await pick(page,626,320,"Pick up vessel");
  await expect(page.locator(".lab-glass")).toHaveCount(1);
  await page.getByTestId("bay-2").click();
  await pick(page,1100,415,"Waste");
  await expect(page.locator(".lab-glass")).toHaveCount(0);
  await pick(page,1100,415,"Waste");
  await expect(page.getByTestId("trash-dropzone")).toBeVisible();
});

test("stage a vial in the 3D rack and run an acquisition",async({page})=>{
  await enter(page);
  await pick(page,566,278,"Ultrapure water");
  await expect(page.getByTestId("bench-slot-station_1")).toContainText("32.00");
  await pick(page,510,546,"Put down on mat");
  await pick(page,395,378,"Vial");
  await pick(page,805,502,"Put down on mat");
  await expect(page.locator(".lab-glass")).toHaveCount(2);
  await pick(page,942,307,"P1000");
  await pick(page,505,410,"Aspirate");
  await expect(page.locator(".spatial-dose output")).toBeVisible();
  await pick(page,805,455,"Dispense");
  await expect(page.locator(".spatial-dose input")).toBeVisible();
  await page.keyboard.press("Escape");
  await pick(page,805,455,"Click to carry");
  await page.getByTestId("bay-4").click();
  await pick(page,244,463,"rack");
  await expect(page.locator(".lab-glass")).toHaveCount(1);
  await pick(page,920,383,"LC-MS/MS");
  await page.locator(".station-bar").getByText("Samples").click();
  await page.getByTestId("seal-rack-vial").click();
  await page.getByTestId("load-rack").click();
  await page.getByRole("button",{name:"Open acquisition console"}).click();
  await page.getByRole("button",{name:"Launch acquisition"}).click();
  await expect(page.getByTestId("run-progress")).toBeVisible();
  await page.locator(".station-bar").getByText(/Results/).click();
  // At the suite's tenfold clock a one-vial sequence lasts under a second, so
  // it is over before Skip to end could be reached; the button has unit tests.
  await expect(page.getByTestId("run-progress")).toHaveCount(0);
  await expect(page.getByRole("link",{name:"Download results"})).toBeVisible();
});

test("start at reception from home and walk to preparation using the keyboard",async({page})=>{
  await page.setViewportSize({width:1280,height:800});
  await page.emulateMedia({reducedMotion:"reduce"});
  await page.goto("/");
  await page.getByRole("button",{name:/Enter the 3D lab/}).click();
  await lockedLook(page);
  await page.mouse.move(640,134);
  await page.getByTestId("fps").press("Enter");
  await expect(page.locator("dialog.spatial-bench")).toHaveAttribute("data-locked","true");
  // Turn, then walk: how far a step goes depends on the frame rate, so walking
  // while turning would take a different path on every machine.
  await look(page,632,0);
  await expect(page.getByTestId("bay-0")).toHaveAttribute("aria-pressed","true");
  await page.keyboard.down("w");
  try {
    await expect(page.getByTestId("bay-1")).toHaveAttribute("aria-pressed","true");
  } finally { await page.keyboard.up("w"); }
  await page.keyboard.down("d");
  try {
    await expect(page.getByTestId("bay-2")).toHaveAttribute("aria-pressed","true");
  } finally { await page.keyboard.up("d"); }
  await page.evaluate(()=>document.exitPointerLock());
  await expect(page.locator("dialog.spatial-bench")).toHaveAttribute("data-locked","false");
  await page.keyboard.press("2");
  await pick(page,778,422,"Analytical balance");
  await expect(page.getByTestId("widget-analytical_balance")).toBeVisible();
  await page.getByTestId("return-room").click();
  await page.keyboard.press("4");
  for(const x of [310,980]){
    await page.mouse.click(x,450);
    await expect(page.locator("dialog.instrument-view")).toBeVisible();
    await page.keyboard.press("Escape");
    await page.getByTestId("return-room").click();
  }
});

test("the FPS reticle takes and weighs a bag with E without opening a station",async({page})=>{
  await enter(page);
  await page.keyboard.press("1");
  await expect(page.getByTestId("bay-0")).toHaveAttribute("aria-pressed","true");
  await lockedLook(page);
  await page.getByTestId("fps").click();
  const bench=page.locator("dialog.spatial-bench");
  await expect(bench).toHaveAttribute("data-locked","true");
  await look(page,-175,-20);
  await expect(bench.locator(".spatial-hint")).toHaveText("Take sample bag");
  await page.keyboard.press("e");
  await expect(bench.getByRole("status")).toContainText("Weighing plate");
  await expect(page.getByTestId("gross-balance-staged-item")).not.toBeAttached();
  await look(page,155,20);
  await expect(bench.locator(".spatial-hint")).toHaveText("Place here");
  await page.keyboard.press("e");
  await expect(page.getByTestId("gross-balance-staged-item")).toBeAttached();
  await expect(bench).toHaveAttribute("data-locked","true");
});
