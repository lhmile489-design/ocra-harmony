/**
 * 本地系统通知（M5-02）：Notification Kit 权限、发布、取消与角标。
 * 不依赖远程推送；点击通过 WantAgent 携带路由参数由 EntryAbility 解析。
 */
import { notificationManager } from '@kit.NotificationKit';
import { common, Want, WantAgent, wantAgent } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { NotificationRoute } from './NotificationPolicy';

const ABILITY_NAME: string = 'EntryAbility';

function notificationAvailable(): boolean {
  return canIUse('SystemCapability.Notification.Notification');
}

export async function isNotificationEnabled(): Promise<boolean> {
  if (!notificationAvailable()) {
    return false;
  }
  try {
    return await notificationManager.isNotificationEnabled();
  } catch (error) {
    return false;
  }
}

/** 请求系统通知授权；返回最终是否已授权。 */
export async function requestNotificationPermission(
  context: common.UIAbilityContext
): Promise<boolean> {
  if (!notificationAvailable()) {
    return false;
  }
  try {
    await notificationManager.requestEnableNotification(context);
  } catch (error) {
    // 用户拒绝或系统不允许弹窗；以最终状态为准。
  }
  return isNotificationEnabled();
}

export async function openNotificationSettings(
  context: common.UIAbilityContext
): Promise<void> {
  if (!notificationAvailable()) {
    throw new Error('notification unavailable');
  }
  await notificationManager.openNotificationSettings(context);
}

function buildWant(bundleName: string, route: NotificationRoute): Want {
  const parameters: Record<string, Object> = {};
  parameters['orcaNotification'] = true;
  parameters['hostId'] = route.hostId;
  parameters['worktreeId'] = route.worktreeId;
  if (route.paneKey !== undefined) {
    parameters['paneKey'] = route.paneKey;
  }
  if (route.executionHost !== undefined) {
    parameters['executionHost'] = route.executionHost;
  }
  const want: Want = {
    bundleName: bundleName,
    abilityName: ABILITY_NAME,
    parameters: parameters
  };
  return want;
}

async function buildWantAgent(
  bundleName: string,
  requestCode: number,
  route: NotificationRoute
): Promise<WantAgent> {
  const info: wantAgent.WantAgentInfo = {
    wants: [buildWant(bundleName, route)],
    actionType: wantAgent.OperationType.START_ABILITY,
    requestCode: requestCode,
    actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
  };
  return wantAgent.getWantAgent(info);
}

async function ensureSlot(sound: boolean): Promise<notificationManager.SlotType> {
  const slotType: notificationManager.SlotType = sound
    ? notificationManager.SlotType.SOCIAL_COMMUNICATION
    : notificationManager.SlotType.OTHER_TYPES;
  try {
    await notificationManager.addSlot(slotType);
  } catch (error) {
    // 槽位已存在时 addSlot 会报错；发布仍可继续。
  }
  return slotType;
}

export async function publishLocalNotification(
  bundleName: string,
  id: number,
  title: string,
  body: string,
  route: NotificationRoute,
  sound: boolean
): Promise<void> {
  if (!notificationAvailable()) {
    throw new Error('notification unavailable');
  }
  const enabled: boolean = await isNotificationEnabled();
  if (!enabled) {
    throw new Error('notification disabled');
  }
  const slotType: notificationManager.SlotType = await ensureSlot(sound);
  const agent: WantAgent = await buildWantAgent(bundleName, id, route);
  const content: notificationManager.NotificationContent = {
    notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
    normal: {
      title: title,
      text: body
    }
  };
  const request: notificationManager.NotificationRequest = {
    id: id,
    content: content,
    wantAgent: agent,
    notificationSlotType: slotType
  };
  try {
    await notificationManager.publish(request);
  } catch (error) {
    const err: BusinessError = error as BusinessError;
    throw new Error(`notification publish failed: ${err.code}`);
  }
}

export async function cancelLocalNotification(id: number): Promise<void> {
  if (!notificationAvailable()) {
    return;
  }
  try {
    await notificationManager.cancel(id);
  } catch (error) {
    // 通知可能已被用户清除。
  }
}

export async function cancelAllLocalNotifications(): Promise<void> {
  if (!notificationAvailable()) {
    return;
  }
  try {
    await notificationManager.cancelAll();
  } catch (error) {
    // 清理失败不影响设置保存。
  }
}

export async function setAppBadge(count: number): Promise<void> {
  if (!notificationAvailable()) {
    return;
  }
  try {
    await notificationManager.setBadgeNumber(Math.max(0, count));
  } catch (error) {
    // 角标失败不影响通知。
  }
}
