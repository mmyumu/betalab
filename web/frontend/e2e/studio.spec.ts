import { expect, test } from "@playwright/test";

test("pour water and powder, reload, then open the same instrument workspace", async ({
  page,
}) => {
  test.setTimeout(75000);
  await page.goto("/");
  await page.locator('a[href="/studio"]').click();
  const pour = page.getByRole("button", { name: "Maintenir pour verser" });
  await expect(pour).toBeVisible();
  await expect(pour).toBeEnabled();
  for (const [source, unit] of [
    ["0", "mL"],
    ["2", "g"],
  ]) {
    await page.locator("select").first().selectOption(source);
    await pour.hover();
    await page.mouse.down();
    await expect(page.locator(".meter b")).not.toContainText("0,000");
    await page.mouse.up();
    await expect(
      page.getByRole("status").filter({ hasText: unit + " transférés" }),
    ).toBeVisible({ timeout: 15000 });
  }
  const contents = page.locator(".info span").last();
  await expect(contents).toContainText("mL +");
  const saved = await contents.innerText();
  const experimentId = new URL(page.url()).searchParams.get("lab");
  await page.reload();
  await expect(contents).toHaveText(saved);
  await expect(contents).toContainText("en suspension");
  await page.locator("select").last().selectOption("3");
  await page.locator("select").first().selectOption("1");
  await pour.hover();
  await page.mouse.down();
  await expect(page.locator(".meter b")).not.toContainText("0,000");
  await page.mouse.up();
  await expect(contents).toContainText("en suspension");
  await page.getByRole("button", { name: "Instruments", exact: true }).click();
  await expect(page).toHaveURL(
    new RegExp("/experiments/" + experimentId + "$"),
    { timeout: 30000 },
  );
  await expect(
    page.getByTestId("bench-slot-station_1").locator("canvas.lab-glass"),
  ).toBeVisible();
});
