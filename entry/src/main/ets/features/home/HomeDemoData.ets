/**
 * M1-02 首页框架的演示数据（与 B1-06 设计稿一致）。
 * M1-05/M1-06 接入真实主机与工作区后替换；本文件不包含业务逻辑。
 */
export enum HomeDemoState {
  NORMAL = 'normal',
  BADGES = 'badges',
  LOADING = 'loading',
  EMPTY = 'empty',
  ERROR = 'error'
}

export class DemoAgent {
  title: string = '';
  needsYou: boolean = false;
  statusLabel: string = '';
  subtitle: string = '';
  metaKind: string = '';
  metaWorktree: string = '';
  metaRepo: string = '';
  time: string = '';
}

export class DemoHost {
  name: string = '';
  online: boolean = false;
  statusPrefix: string = '';
  detailSuffix: string = '';
  badge: number = 0;
}

function agent(
  title: string,
  needsYou: boolean,
  statusLabel: string,
  subtitle: string,
  metaKind: string,
  metaWorktree: string,
  metaRepo: string,
  time: string
): DemoAgent {
  const item = new DemoAgent();
  item.title = title;
  item.needsYou = needsYou;
  item.statusLabel = statusLabel;
  item.subtitle = subtitle;
  item.metaKind = metaKind;
  item.metaWorktree = metaWorktree;
  item.metaRepo = metaRepo;
  item.time = time;
  return item;
}

function host(
  name: string,
  online: boolean,
  statusPrefix: string,
  detailSuffix: string,
  badge: number
): DemoHost {
  const item = new DemoHost();
  item.name = name;
  item.online = online;
  item.statusPrefix = statusPrefix;
  item.detailSuffix = detailSuffix;
  item.badge = badge;
  return item;
}

export const DEMO_AGENTS: DemoAgent[] = [
  agent('Investigate mobile la…', true, '等待输入', '应该先运行哪个测试套件？', 'c', 'manta-1', 'orca', '刚刚'),
  agent('Mobile lag 5', false, '', '正在运行聚焦检查', 'x', 'otter-3', 'mobile', '2 分钟'),
  agent('重构 auth 模块', false, '', '读取 src/auth/middleware.ts', 'c', 'squid-4', 'runtime', '9 分钟')
];

export const DEMO_HOSTS: DemoHost[] = [
  host('MacBook Pro', true, '', '3 个工作区 · 1 个活跃 · macOS', 2),
  host('dev-server', false, '离线', ' · 仅限同一 Wi-Fi · Linux', 0)
];
