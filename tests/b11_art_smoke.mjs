import { chromium } from "playwright";
import fs from "node:fs/promises";

const url = "http://127.0.0.1:8766/playtest/b11/index.html";
const browser = await chromium.launch({headless:true});
try {
  const page = await browser.newPage({viewport:{width:1366,height:768}});
  const errors = [];
  page.on("pageerror", e => errors.push(String(e)));
  page.on("console", m => {if(m.type()==="error") errors.push(m.text())});
  await page.goto(url,{waitUntil:"load"});
  await page.waitForFunction(() => Object.keys(imgs).length === 5,{timeout:15000});
  await page.getByRole("button",{name:"Войти в кабинет"}).click();
  await page.waitForTimeout(300);
  await fs.mkdir("build/screenshots",{recursive:true});
  await page.screenshot({path:"build/screenshots/b11-art-1366.png"});
  const x0 = await page.evaluate(() => player.x);
  await page.keyboard.down("d"); await page.waitForTimeout(420); await page.keyboard.up("d");
  const x1 = await page.evaluate(() => player.x);
  if(x1<=x0+25) throw new Error("WASD fails to move");
  await page.getByRole("button",{name:"Осмотреть отцовский стол"}).click();
  await page.getByRole("button",{name:"Открыть обычный ящик"}).waitFor({timeout:9000});
  await page.getByRole("button",{name:"Открыть обычный ящик"}).click();
  if(!await page.evaluate(() => drawerOpen)) throw new Error("Desk state did not change");
  await page.screenshot({path:"build/screenshots/b11-art-drawer-open.png"});
  await page.getByRole("button",{name:"Отойти от стола"}).click();
  await page.getByRole("button",{name:"Подойти к Марте"}).click();
  await page.getByRole("button",{name:"Что случилось во время обыска?"}).waitFor({timeout:11000});
  if(errors.length) throw new Error("Browser errors: "+errors.join(" | "));
  console.log("B11 ART SMOKE PASSED: images, movement, desk, drawer state, Marta dialogue");
  await page.close();
} finally {await browser.close()}
