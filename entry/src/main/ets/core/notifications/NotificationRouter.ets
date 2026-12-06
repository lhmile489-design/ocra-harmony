/**
 * 通知点击路由（M5-02）：EntryAbility 解析 Want 后投递，HomeFrame 就绪后消费。
 * 冷启动时先缓存 pending，热启动时直接通知已注册的监听者。
 */
import { NotificationRoute } from './NotificationPolicy';

export type NotificationRouteListener = (route: NotificationRoute) => void;

export class NotificationRouter {
  private static pending: NotificationRoute | null = null;
  private static listener: NotificationRouteListener | null = null;

  static deliver(route: NotificationRoute): void {
    const listener: NotificationRouteListener | null = NotificationRouter.listener;
    if (listener !== null) {
      listener(route);
      return;
    }
    NotificationRouter.pending = route;
  }

  static setListener(listener: NotificationRouteListener): void {
    NotificationRouter.listener = listener;
    const pending: NotificationRoute | null = NotificationRouter.pending;
    if (pending !== null) {
      NotificationRouter.pending = null;
      listener(pending);
    }
  }

  static clearListener(listener: NotificationRouteListener): void {
    if (NotificationRouter.listener === listener) {
      NotificationRouter.listener = null;
    }
  }

  static take(): NotificationRoute | null {
    const pending: NotificationRoute | null = NotificationRouter.pending;
    NotificationRouter.pending = null;
    return pending;
  }
}
