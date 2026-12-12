import * as vscode from "vscode";
import { msUntilNextDay } from "../../shared/src/tags";

/**
 * Calls `fn` at the start of each local day, when a dated snooze can wake,
 * so what's drawn by the day (chips, heading progress) is drawn again.
 * Reading only; stopped with the extension.
 */
export function onDayTurn(context: vscode.ExtensionContext, fn: () => void): void {
  let timer: ReturnType<typeof setTimeout>;
  const schedule = () => {
    // A second past midnight, so the new day has surely begun.
    timer = setTimeout(() => {
      fn();
      schedule();
    }, msUntilNextDay() + 1000);
  };
  schedule();
  context.subscriptions.push({ dispose: () => clearTimeout(timer) });
}
