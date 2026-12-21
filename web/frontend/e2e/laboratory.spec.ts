import { expect, test } from "@playwright/test";

test("prepare a vial in a blank lab, transfer it to the rack and reopen the same run", async ({
  page,
}) => {
  test.setTimeout(80000);
  await page.goto("/");
  await page.getByRole("button", { name: "New experiment" }).click();
  await expect(page.getByTestId("widget-workbench")).toBeVisible({
    timeout: 30000,
  });
  const url = page.url();
  await expect(page.getByTestId("widget-workbench")).toBeVisible();
  const first = page.getByTestId("bench-slot-station_1").locator("canvas.lab-glass");
  const second = page.getByTestId("bench-slot-station_2").locator("canvas.lab-glass");
  const panel = page.getByRole("dialog");
  await page.getByTestId("stock-station_1").click();
  await page.getByTestId("stock-water").click();
  await expect(first).toBeVisible();
  await page.getByTestId("stock-station_2").click();
  await panel.getByRole("button", { name: "Vial", exact: true }).click();
  await first.dragTo(second);
  await expect(panel.locator(".pour")).toBeEnabled();
  await panel.locator(".pour").hover();
  await page.mouse.down();
  await expect
    .poll(async () =>
      parseFloat(
        (await panel.locator(".meter b").innerText()).replace(",", "."),
      ),
    )
    .toBeGreaterThan(0.25);
  await page.mouse.up();
  await expect(panel.locator(".feedback")).toContainText("transferred");
  await panel.getByTestId("return-lab").click();
  await expect(page).toHaveURL(url);
  await second.dragTo(first);
  await expect(panel.locator(".pick select").first()).toHaveValue("1");
  await panel.getByTestId("return-lab").click();
  await page.getByTestId("stage-analysis").click();
  await page.getByTestId("locate-rack").click();
  await expect(page.getByTestId("widget-rack")).toBeVisible();
  await page.getByTestId("locate-instrument").click();
  await expect(page.getByTestId("widget-instrument")).toBeVisible();
  await page.getByTestId("open-notebook").click();
  await page.getByTestId("rack-vial").click();
  await expect(page.getByTestId("rack-count")).toHaveText("1 / 12");
  await page.getByTestId("seal-rack-vial").click();
  await page.getByTestId("load-rack").click();
  await page.getByRole("button", { name: "Open acquisition console" }).click();
  await page.getByRole("button", { name: "Launch acquisition" }).click();
  await expect(page.getByTestId("run-progress")).toBeVisible();
  await page.getByTestId("stage-results").click();
  const results = page.locator(".lab-records");
  // At the suite's tenfold clock a one-vial sequence lasts under a second, so
  // it is over before Skip to end could be reached; the button has unit tests.
  await expect(results.getByTestId("run-progress")).toHaveCount(0);
  await expect(
    results.getByRole("link", { name: "Download results" }),
  ).toBeVisible();
  await expect(
    results.getByTestId("transition-chromatogram").first(),
  ).toBeVisible();
  await page.reload();
  await page.getByTestId("open-notebook").click();
  await expect(page.getByTestId("rack-count")).toHaveText("1 / 12");
});

test("an open spin loses solution, retains the ISTD and yields an injectable extract", async ({ page, request }) => {
  test.setTimeout(80000);
  const api = "http://127.0.0.1:8010/experiments";
  const { id } = await (await request.post(api)).json();
  const post = async (path: string, data?: object) => {
    const response = await request.post(`${api}/${id}/${path}`, { data });
    expect(response.ok(), await response.text()).toBeTruthy();
    return response.json();
  };
  const tube = (await post("debug/tool-presets/apple_slurry_centrifuge_tube/spawn", {
    destination_kind: "workbench_slot", destination_id: "station_1",
  })).workbench.slots[0].tool.id;
  const vial = (await post("workbench/slots/station_2/place-tool", { tool_id: "sample_vial_lcms" })).workbench.slots[1].tool.id;
  for (const [liquid_id, volume_ml] of [["istd_solution", 0.05], ["acetonitrile_extraction", 10], ["quechers_salts", 1]]) {
    await post(`workbench/tools/${tube}/liquids`, { liquid_id, volume_ml });
  }
  await post(`workbench/tools/${tube}/close`);
  await post("vortex/tool/workbench?source_slot_id=station_1");
  await post("vortex/start");
  const phase = async (device: string) => {
    const exp = await (await request.get(`${api}/${id}`)).json();
    return exp.workspace.widgets.find((w: {id: string}) => w.id === device).tool.quechers_state.phase;
  };
  await expect.poll(() => phase("vortex"), {timeout: 10000}).toBe("mixed");
  await post("vortex/tool/move-to-workbench?target_slot_id=station_1");
  await post(`workbench/tools/${tube}/open`);
  await post("dnd/move", {
    entity: {kind:"tool", id:tube}, source: {kind:"workbench",id:"station_1"},
    destination:{kind:"centrifuge",id:"centrifuge"},
  });
  await post("centrifuge/start");
  await expect.poll(() => phase("centrifuge"), {timeout: 16000}).toBe("separated");
  await post("pipette/aspirate", {tool_id:tube,delta_volume_ml:0.4});
  const prepared = await post("pipette/dispense", {tool_id:vial,delta_volume_ml:0.4});
  expect(prepared.material_losses).toHaveLength(1);
  expect(prepared.material_losses[0].liquid_ml.acetonitrile_extraction).toBeCloseTo(9.5);
  expect(prepared.workbench.slots[1].tool.injection_context.istd_volume_ml).toBeGreaterThan(0);

  await page.goto(`/experiments/${id}`);
  await page.getByTestId("stage-analysis").click();
  await page.getByTestId("locate-rack").click();
  await expect(page.getByTestId("widget-rack")).toBeVisible();
  await page.getByTestId("locate-instrument").click();
  await expect(page.getByTestId("widget-instrument")).toBeVisible();
  await page.getByTestId("open-notebook").click();
  const report = page.getByTestId("prep-report");
  await expect(report).toContainText("Uncapped centrifugation");
  await expect(report).toContainText("9.5475 mL");
  await expect(report).toContainText("ISTD added before salts");
  await page.getByTestId("rack-vial").click();
  await page.getByTestId("seal-rack-vial").click();
  await page.getByTestId("load-rack").click();
  await page.getByRole("button", { name: "Open acquisition console" }).click();
  await page.getByRole("button", { name: "Launch acquisition" }).click();
  await expect(page.getByTestId("run-progress")).toBeVisible();
  await page.getByTestId("stage-results").click();
  const results = page.locator(".lab-records");
  await expect(results.getByTestId("run-progress")).toHaveCount(0);
  await expect(results.getByTestId("transition-chromatogram").first()).toBeVisible();
  const final = await (await request.get(`${api}/${id}`)).json();
  expect(final.workspace.widgets.find((w: {id: string}) => w.id === "instrument").sequence_runs.at(-1).injections[0].status).toBe("ok");
});
