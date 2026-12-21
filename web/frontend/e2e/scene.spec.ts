import { expect, test } from "@playwright/test";

// The 3D bench is rendered in WebGL, which CI runners draw in software: a
// pointer move that redraws the scene can take a second there. Its tests get
// the time a slow frame rate needs, not the budget of a 2D page.
const webglTimeout = 180_000;
const webglExpect = expect.configure({ timeout: 15_000 });

test("move the LIMS and the bench without unlocking and retain both positions", async ({
  page,
}) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const surface = page.getByTestId("widget-workspace");
  await expect(surface).toBeVisible({ timeout: 20000 });
  const getPosition = (id: string) =>
    page
      .getByTestId("widget-" + id)
      .evaluate((el) => [el.offsetLeft, el.offsetTop]);
  const positions = new Map<string, number[]>();
  for (const id of ["lims", "workbench"]) {
    const handle = page
      .getByTestId("widget-" + id)
      .locator("[data-widget-drag-handle]")
      .first();
    await handle.scrollIntoViewIfNeeded();
    const before = await getPosition(id);
    const box = (await handle.boundingBox())!;
    const startX = box.x + box.width * 0.35;
    const startY = box.y + box.height * 0.5;
    await page.mouse.move(startX, startY);
    await page.mouse.down();
    await page.mouse.move(startX + 48, startY + 35, { steps: 10 });
    await page.mouse.up();
    const expected = [before[0] + 48, before[1] + 35];
    await expect.poll(() => getPosition(id)).toEqual(expected);
    positions.set(id, expected);
    await expect(
      page.getByRole("status").filter({ hasText: "Saved" }),
    ).toBeVisible();
  }
  await page.reload();
  await expect(surface).toBeVisible();
  for (const [id, position] of positions)
    await expect.poll(() => getPosition(id)).toEqual(position);
});

test("the first objective follows the equipment on the worktop", async ({
  page,
}) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const task = page.getByTestId("current-objective");
  await expect(task).toContainText("Add the gross balance");
  await page.getByTestId("locate-gross_balance").click();
  await expect(task).toContainText("Open the basket");
  await page.getByTestId("stage-analysis").click();
  await expect(task).toContainText("rack");
  await page.getByTestId("stage-intake").click();
  await expect(task).toContainText("Open the basket");
});

test("drag a received bag from the open basket onto the new balance with the mouse", async ({
  page,
}) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await page.getByTestId("locate-gross_balance").click();
  await expect(page.getByTestId("gross-balance-dropzone")).toBeVisible();
  await page.getByTestId("basket-open-button").click();
  const bag = page.getByTestId("basket-received-bag");
  const plate = page
    .getByTestId("gross-balance-dropzone")
    .getByText("Drop object here");
  await plate.scrollIntoViewIfNeeded();
  await expect(bag).toBeInViewport();
  await bag.dragTo(plate);
  await expect(page.getByTestId("basket-dialog-overlay")).toHaveCount(0);
  await expect(page.getByTestId("current-objective")).toContainText(
    "Weight captured",
  );
});

test("take supplies from an empty station and pour onto the selected vessel", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const first = page.getByTestId("bench-slot-station_1");
  const second = page.getByTestId("bench-slot-station_2");
  await expect(first.getByRole("button", { name: "Tube", exact: true })).toHaveCount(0);
  await page.getByTestId("stock-station_1").click();
  await page.getByTestId("stock-water").click();
  await expect(first.locator("canvas.lab-glass")).toBeVisible();
  await page.getByTestId("stock-station_2").click();
  await page.getByRole("dialog").getByRole("button", { name: "Vial", exact: true }).click();
  await expect(second.locator("canvas.lab-glass")).toBeVisible();
  const cap = first.locator(".vessel-cap");
  await cap.click();
  await expect(cap).toHaveAttribute("data-sealed", "true");
  await cap.click();
  await expect(cap).toHaveAttribute("data-sealed", "false");
  await first.locator("canvas.lab-glass").dragTo(second.locator("canvas.lab-glass"));
  const pair = page.getByRole("dialog").locator(".pick select");
  await expect(pair.first()).toHaveValue("0");
  await expect(pair.last()).toHaveValue("1");
});

test("arrange one station independently, reload and return it to its stand", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const grip = page.getByTestId("move-station_1");
  // Measure the station, not its grip: once moved, a Return to bench button
  // joins the grip in the centred title row and shifts it sideways.
  const station = grip.locator("xpath=ancestor::article[1]");
  await expect(grip).toBeVisible();
  const handle = (await grip.boundingBox())!;
  const start = (await station.boundingBox())!;
  const other = page.getByTestId("move-station_2").locator("xpath=ancestor::article[1]");
  const second = await other.boundingBox();
  await page.mouse.move(handle.x + 12, handle.y + 10);
  await page.mouse.down();
  await page.mouse.move(handle.x - 58, handle.y + 110, { steps: 10 });
  await page.mouse.up();
  await expect.poll(async () => (await station.boundingBox())?.x).toBe(start.x - 70);
  expect(await other.boundingBox()).toEqual(second);
  await page.reload();
  await expect(grip).toBeVisible();
  await expect.poll(async () => (await station.boundingBox())?.y).toBe(start.y + 100);
  await grip.press("Home");
  await expect.poll(async () => (await station.boundingBox())?.x).toBe(start.x);
});

test("pan the room and return to a station through the lab map", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const world = page.locator(".lab-world");
  await expect(world).toBeVisible();
  const bounds = (await world.boundingBox())!;
  const x = bounds.x + 12;
  await page.mouse.move(x, bounds.y + 350);
  await page.mouse.down();
  await page.mouse.move(x, bounds.y + 90, { steps: 8 });
  await page.mouse.up();
  await expect.poll(() => world.evaluate(el => el.scrollTop)).toBeGreaterThan(200);
  await page.getByRole("button", { name: "Lab map" }).click();
  await page.locator(".room-map").getByRole("button", { name: "Station 1" }).click();
  await expect(page.getByTestId("move-station_1")).toBeInViewport();
  await expect(page.locator(".room-map")).toHaveCount(0);
  await page.getByTestId("stock-station_1").click();
  await page.getByRole("dialog").locator('[data-glass="vial"]').click();
  await expect(page.locator("canvas.lab-glass")).toBeVisible();
});

test("equipment shading belongs to the visible device even with the inventory closed", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await page.getByTestId("stage-extraction").click();
  await page.getByTestId("locate-centrifuge").click();
  const drum = page.getByTestId("widget-centrifuge").locator("linearGradient[id$='-body']");
  await expect(drum).toHaveCount(1);
  expect(await drum.evaluate(node => document.getElementById(node.id) === node)).toBe(true);
});

test("the map can recover an obscured station", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const first = page.getByTestId("move-station_1");
  const second = page.getByTestId("move-station_2");
  await expect(first).toBeVisible();
  const a = (await first.boundingBox())!;
  const b = (await second.boundingBox())!;
  await page.mouse.move(a.x + 10, a.y + 10);
  await page.mouse.down();
  await page.mouse.move(b.x + 10, b.y + 10, { steps: 8 });
  await page.mouse.up();
  await page.getByRole("button", { name: "Lab map" }).click();
  await page.getByRole("combobox", { name: "Find equipment" }).selectOption({ label: "Station 1" });
  await expect(first).toBeFocused();
  await page.keyboard.press("Home");
  await expect.poll(async () => (await first.boundingBox())?.x).toBe(a.x);
});

test("load a tube, operate the vortex and return it from the close-up", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const first = page.getByTestId("bench-slot-station_1");
  await page.getByTestId("stock-station_1").click();
  await page.getByRole("dialog").getByRole("button", { name: "Tube", exact: true }).click();
  await expect(first.locator("canvas.lab-glass")).toBeVisible();
  await page.getByTestId("stage-extraction").click();
  await page.getByTestId("locate-vortex").click();
  await page.getByTestId("inspect-vortex").click();
  const detail = page.getByRole("dialog");
  await detail.getByTestId("load-station_1").click();
  await expect(detail.getByTestId("unload-station_2")).toBeVisible();
  await expect(detail.locator("[data-cap=open]")).toHaveCount(1);
  await expect(detail.locator("[data-layer=liquid]")).toHaveCount(0);
  await detail.getByTestId("seal-tool").click();
  await expect(detail.locator("[data-cap=closed]")).toHaveCount(1);
  await expect(detail.getByTestId("seal-tool")).toHaveAccessibleName("Open");
  await detail.getByTestId("cycle-start").click();
  await expect(detail.locator("[data-running=true]").first()).toBeVisible();
  await expect(detail.getByTestId("unload-station_2")).toBeDisabled();
  await detail.getByTestId("unload-station_2").click({ timeout: 15000 });
  await expect(detail.getByTestId("load-station_2")).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(detail).toHaveCount(0);
  await expect(page.getByTestId("bench-slot-station_2").locator("canvas.lab-glass")).toBeVisible();
});

test("move the same open tube through a cold bath and centrifuge", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const first = page.getByTestId("bench-slot-station_1");
  await page.getByTestId("stock-station_1").click();
  await page.getByRole("dialog").getByRole("button", { name: "Tube", exact: true }).click();
  await expect(first.locator("canvas.lab-glass")).toBeVisible();
  await page.getByTestId("stage-extraction").click();
  for (const id of ["ice_bath", "centrifuge"]) {
    await page.getByTestId("locate-" + id).click();
    await page.getByTestId("inspect-" + id).click();
    const detail = page.getByRole("dialog");
    await detail.getByTestId("load-station_1").click();
    await expect(detail.locator("[data-cap=open]")).toHaveCount(1);
    await expect(detail.locator("[data-layer=liquid]")).toHaveCount(0);
    await detail.getByTestId("unload-station_1").click();
    await expect(detail.getByTestId("load-station_1")).toBeVisible();
    await detail.getByRole("button", { name: /Back to bench/ }).click();
    await expect(first.locator("canvas.lab-glass")).toBeVisible();
  }
});

test("watch a loaded centrifuge separate the sample from its power switch", async ({ page, request }) => {
  const api = "http://127.0.0.1:8010/experiments";
  const { id } = await (await request.post(api)).json();
  const spawn = await request.post(`${api}/${id}/debug/tool-presets/vortexed_slurry_centrifuge_tube/spawn`, {
    data: { destination_kind: "workbench_slot", destination_id: "station_1" },
  });
  expect(spawn.ok()).toBe(true);
  await page.goto(`/experiments/${id}`);
  await page.getByTestId("stage-extraction").click();
  await page.getByTestId("locate-centrifuge").click();
  await page.getByTestId("inspect-centrifuge").click();
  const detail = page.getByRole("dialog");
  await detail.getByTestId("load-station_1").click();
  await expect(detail.locator("[data-layer=liquid]")).toHaveCount(1);
  await expect(detail.locator("[data-layer=solid]")).toHaveCount(0);
  await detail.getByTestId("centrifuge-illustration").getByRole("button", { name: /start/i }).click();
  await expect(detail.locator(".rotor-orbit")).toBeAttached();
  await expect(detail.locator("[data-layer=solid]")).toHaveCount(1, { timeout: 16000 });
  await expect(detail.locator("[data-layer=liquid]")).toHaveCount(1);
});

test("handle caps on the 3D bench and pour from the water tube into the vial", async ({ page }) => {
  test.setTimeout(webglTimeout);
  const expect = webglExpect;
  await page.emulateMedia({ reducedMotion: "reduce" });
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await page.getByTestId("spatial").click();
  const bench = page.locator("dialog.spatial-bench");
  const inventory = bench.getByRole("button", { name: /Inventory/ });
  await inventory.click();
  await page.getByTestId("stock-water").click();
  await inventory.click();
  await page.locator(".bench-stockroom").getByRole("button", { name: "Vial", exact: true }).click();
  await expect(page.locator("canvas.lab-glass")).toHaveCount(2);
  const cap = page.getByTestId("bench-slot-station_1").locator(".vessel-cap");
  // The initial camera frames the loose cap on the left of the tube.
  await expect(cap).toBeEnabled();
  await page.mouse.move(424,493);
  await expect(bench.locator(".spatial-hint")).toContainText("Close");
  await page.mouse.click(424,493);
  await expect(cap).toHaveAttribute("data-sealed", "true");
  await expect(bench).toHaveAttribute("aria-busy","false");
  await page.mouse.move(508,298);
  await expect(bench.locator(".spatial-hint")).toContainText("Open");
  await page.mouse.click(508,298);
  await expect(cap).toHaveAttribute("data-sealed", "false");
  await expect(bench).toHaveAttribute("aria-busy","false");
  await page.mouse.move(508,400);
  await expect(bench.locator(".spatial-hint")).toContainText("Click to carry");
  await page.mouse.click(508,400);
  await page.mouse.move(801,446);
  await expect(bench.locator(".spatial-hint")).toContainText("Hold to pour");
  await page.mouse.down();
  await expect.poll(async()=>parseFloat(await bench.locator(".spatial-hint").innerText())).toBeGreaterThan(.1);
  await page.mouse.up();
  await expect(page.locator(".transfer-view")).toHaveCount(0);
  await page.keyboard.press("r");
  await bench.getByRole("button", { name: /Back to lab/ }).click();
  await expect(page.getByTestId("bench-slot-station_2")).toContainText("Ultrapure water");
});

test("move the reception tote by its body without opening it", async ({ page }) => {
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  const tote = page.getByTestId("basket-open-button");
  await expect(tote).toBeVisible();
  const box = (await tote.boundingBox())!;
  const x = box.x + box.width/2, y = box.y + box.height/2;
  await page.mouse.move(x, y);
  await page.mouse.down();
  await page.mouse.move(x - 80, y + 50, { steps: 10 });
  await page.mouse.up();
  await expect.poll(async () => (await tote.boundingBox())?.x).toBeCloseTo(box.x - 80, 0);
  await expect(page.getByTestId("basket-dialog-overlay")).toHaveCount(0);
  await tote.click();
  await expect(page.getByTestId("basket-dialog-overlay")).toBeVisible();
});

test("take stock from the shelf and pipette it into a vial from the 3D rack", async ({ page }) => {
  test.setTimeout(webglTimeout);
  const expect = webglExpect;
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await page.getByTestId("spatial").click();
  const bench = page.locator("dialog.spatial-bench");
  await expect(bench).toBeVisible();
  async function pick(x: number, y: number, label: string) {
    await page.mouse.move(x, y);
    await expect(bench.locator(".spatial-hint")).toContainText(label);
    await page.mouse.click(x, y);
  }
  await pick(389, 175, "Inventory");
  await expect(page.locator(".bench-stockroom")).toBeVisible();
  await page.keyboard.press("Escape");
  await pick(566, 278, "Ultrapure water");
  await expect(page.getByTestId("bench-slot-station_1")).toContainText("32.00 mL");
  await pick(510,546,"Put down on mat");
  await pick(395,378,"Vial");
  await pick(805,502,"Put down on mat");
  await expect(page.locator(".lab-glass")).toHaveCount(2);
  await pick(942, 307, "P1000");
  await bench.getByRole("spinbutton").fill("250");
  await pick(505, 410, "Aspirate");
  await expect(bench.locator("output")).toHaveText("250 µL");
  await pick(805, 455, "Dispense");
  await expect(bench.getByRole("spinbutton")).toBeVisible();
  await page.keyboard.press("Escape");
  await expect(bench).toBeVisible();
  await expect(bench.getByRole("spinbutton")).toHaveCount(0);
  await page.reload();
  await expect(page.getByTestId("bench-slot-station_2")).toContainText("0.25 mL");
  await expect(page.getByTestId("bench-slot-station_1")).toContainText("31.75 mL");
});

test("carry a solvent reserve onto the mat and keep its location after reload", async ({ page }) => {
  test.setTimeout(webglTimeout);
  const expect = webglExpect;
  await page.setViewportSize({ width: 1280, height: 800 });
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await page.getByTestId("spatial").click();
  const bench = page.locator("dialog.spatial-bench");
  await expect(bench).toBeVisible();
  await page.mouse.move(652, 274);
  await expect(bench.locator(".spatial-hint")).toContainText("Acetonitrile");
  await page.mouse.click(652,274);
  await page.mouse.move(930,565);
  await expect(bench.locator(".spatial-hint")).toContainText("Put down on mat");
  await page.mouse.click(930,565);
  await expect(page.getByTestId("bench-slot-station_1")).toContainText("24.00 mL");
  await page.reload();
  await page.getByTestId("spatial").click();
  await expect(bench).toBeVisible();
  await page.mouse.move(930, 470);
  await expect(bench.locator(".spatial-hint")).toContainText("Acetonitrile");
});
