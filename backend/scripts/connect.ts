/** Dev helper: checks the Composio connection and prints OAuth links for each toolkit. */
import { Composio } from "@composio/core";
import { GoogleAdkProvider } from "@composio/google-adk";
import { config } from "../src/config";

const userId = process.argv[2] ?? process.env.MOUSSE_USER_ID?.trim() ?? "default-user";
const composio = new Composio({ provider: new GoogleAdkProvider() });
const session = await composio.create(userId, { toolkits: [...config.toolkits] });

const tools = await session.tools();
console.log(`Session ok for "${userId}" — ${tools.length} tools:`, tools.map((tool) => tool.name));

for (const toolkit of config.toolkits) {
  try {
    const request = await session.authorize(toolkit);
    console.log(`\n[${toolkit}] connect: ${request.redirectUrl}`);
  } catch (error) {
    console.log(`\n[${toolkit}] authorize failed:`, error instanceof Error ? error.message : error);
  }
}
