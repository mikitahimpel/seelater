import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";
import { tryCall, type BrowserError } from "./browser-error.ts";

export interface Alarm {
  readonly name: string;
  readonly scheduledTime: number;
  readonly periodInMinutes: number | null;
}

export interface AlarmSchedule {
  readonly delayInMinutes?: number;
  readonly periodInMinutes?: number;
}

export class Alarms extends Context.Service<
  Alarms,
  {
    readonly create: (name: string, schedule: AlarmSchedule) => Effect.Effect<void, BrowserError>;
    readonly clear: (name: string) => Effect.Effect<boolean, BrowserError>;
    readonly list: Effect.Effect<ReadonlyArray<Alarm>, BrowserError>;
    readonly fired: Stream.Stream<Alarm>;
  }
>()("@seelater/ext-platform/Alarms") {}

const fromBrowser = (alarm: browser.alarms.Alarm): Alarm => ({
  name: alarm.name,
  scheduledTime: alarm.scheduledTime,
  periodInMinutes: alarm.periodInMinutes ?? null,
});

export const layer: Layer.Layer<Alarms> = Layer.succeed(Alarms)({
  create: (name, schedule) =>
    Effect.sync(() => {
      const info: browser.alarms._CreateAlarmInfo = {};
      if (schedule.delayInMinutes !== undefined) info.delayInMinutes = schedule.delayInMinutes;
      if (schedule.periodInMinutes !== undefined) info.periodInMinutes = schedule.periodInMinutes;
      browser.alarms.create(name, info);
    }),
  clear: (name) => tryCall("alarms.clear", () => browser.alarms.clear(name)),
  list: Effect.map(
    tryCall("alarms.getAll", () => browser.alarms.getAll()),
    (alarms) => alarms.map(fromBrowser),
  ),
  fired: Stream.callback<Alarm>((queue) => {
    const listener = (alarm: browser.alarms.Alarm) => Queue.offerUnsafe(queue, fromBrowser(alarm));
    return Effect.acquireRelease(
      Effect.sync(() => browser.alarms.onAlarm.addListener(listener)),
      () => Effect.sync(() => browser.alarms.onAlarm.removeListener(listener)),
    );
  }),
});
