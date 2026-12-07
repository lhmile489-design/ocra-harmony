/**
 * B1-06 首页框架 + 悬浮 5 Tab（M1-02）。
 * 设计依据：docs/design/B1-06-home-frame-*-spec.png 与 DESIGN.md 第 3、4、6、8 节。
 * 本任务只交付框架与状态稿；真实主机/工作区数据由 M1-05/M1-06 接入。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import {
  DividerShowType,
  HdsNavigation,
  HdsNavigationTitleMode,
  HdsNavigationMenuContentOptions,
  HdsTabs,
  HdsTabsController,
  ScrollEffectType,
  TitleSize,
  hdsMaterial
} from '@kit.UIDesignKit';
import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MaterialUtil } from '../../ui/MaterialUtil';
import BuildProfile from 'BuildProfile';
import { OrcaTabIcon } from '../../ui/TabIcons';
import { ProbeContent } from '../../pages/ProbePage';
import { CryptoProbeContent } from '../../pages/CryptoProbePage';
import { StorageProbeContent } from '../../pages/StorageProbePage';
import { TransportProbeContent } from '../../pages/TransportProbePage';
import { RelayProbeContent } from '../../pages/RelayProbePage';
import { DevToolsContent } from '../../pages/DevToolsPage';
import { AppearanceContent, SettingsContent } from '../settings/SettingsPage';
import { TerminalKeysContent, TerminalSettingsContent } from '../settings/TerminalSettingsPage';
import { AboutContent } from '../settings/AboutPage';
import { TroubleshootContent } from '../diagnostics/TroubleshootPage';
import { ConnectionLogContent } from '../diagnostics/ConnectionLogPage';
import { DEMO_AGENTS, DEMO_HOSTS, DemoAgent, DemoHost, HomeDemoState } from './HomeDemoData';
import { pairingIntake, PairingLinkListener, PairingPairedListener } from '../pairing/PairingIntake';
import { extractPairingCodeFromUrl } from '../pairing/PairingOffer';
import { PairCodeSheet } from '../pairing/PairCodeSheet';
import { PairConfirmContent, PairConfirmParam } from '../pairing/PairConfirmPage';
import { PairScanContent } from '../pairing/PairScanPage';
import { OnboardingContent } from '../onboarding/OnboardingPage';
import { SessionViewPreference } from '../onboarding/SessionViewPreference';
import { PairingResult } from '../pairing/PairingService';
import { getPairingRuntime, PairingRuntime } from '../pairing/PairingRuntime';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { HostConnectionSnapshot, HostConnectionState } from '../hosts/HostConnectionManager';
import { displayHostEndpoint } from '../hosts/HostEndpoint';
import { connectionPathLabel } from '../hosts/ConnectionPathLabel';
import { removeHostWithIntent } from '../hosts/HostRemoval';
import { HostEditContent } from '../hosts/HostEditPage';
import { ProtocolBlockContent } from '../hosts/ProtocolBlockPage';
import { TerminalProbeContent } from '../../pages/TerminalProbePage';
import { SessionContent, SessionParam } from '../terminal/SessionPage';
import { NotificationSettingsContent } from '../notifications/NotificationSettingsPage';
import { NotificationRouter, NotificationRouteListener } from '../../core/notifications/NotificationRouter';
import { NotificationRoute } from '../../core/notifications/NotificationPolicy';
import { HostEditParam, ProtocolBlockParam } from '../hosts/HostRoutes';
import { AgentsTabContent } from '../agents/AgentsTab';
import { HostWorkspacesContent, HostWorkspacesParam } from '../hosts/HostWorkspacesPage';
import {
  WorktreeAgentItem,
  WorktreeRow,
  agentDetail,
  agentIsWorking,
  agentNeedsYou,
  agentTitle,
  formatRelativeTime
} from '../worktrees/WorktreeModels';

// 设计稿状态切换：交付时保持 NORMAL / false；验证其它状态时临时改为对应值。
const DEMO_STATE_OVERRIDE: HomeDemoState = HomeDemoState.NORMAL;
const FORCE_NO_MATERIAL: boolean = false;
const FORCE_WIDTH_320: boolean = false;

class HomeTabDef {
  id: string = '';
  labelKey: string = '';
}

const HOME_TABS: HomeTabDef[] = [
  { id: 'feed', labelKey: 'm3_000' },
  { id: 'bots', labelKey: '' },
  { id: 'agents', labelKey: 'm3_001' },
  { id: 'usage', labelKey: 'm3_002' },
  { id: 'automations', labelKey: 'm3_003' }
];

@ComponentV2
export struct HomeFrameContent {
  @Local pathStack: NavPathStack = new NavPathStack();
  @Local activeTab: number = 0;
  @Local languageTick: number = 0;
  private languageUnsubscribe: (() => void) | null = null;
  @Local demoState: HomeDemoState = DEMO_STATE_OVERRIDE;
  @Local pairSheetVisible: boolean = false;
  @Local pairedHosts: StoredHostProfile[] = [];
  @Local hostListLoaded: boolean = false;
  @Local hostStates: HostConnectionSnapshot[] = [];
  @Local menuHostId: string = '';
  @Local removeHostId: string = '';
  private linkListener: PairingLinkListener | null = null;
  private pairedListener: PairingPairedListener | null = null;
  private connectionListener: (() => void) | null = null;
  private runtime: PairingRuntime | null = null;
  private blockPushedFor: string = '';
  @Local worktreeRows: WorktreeRow[] = [];
  @Local agentItems: WorktreeAgentItem[] = [];
  @Local worktreesLoading: boolean = false;
  @Local worktreesError: boolean = false;
  private worktreeListener: (() => void) | null = null;
  private notificationRouteListener: NotificationRouteListener | null = null;
  private pendingNotificationRoute: NotificationRoute | null = null;
  private readonly materialEnabled: boolean = MaterialUtil.supported() && !FORCE_NO_MATERIAL;
  private readonly homeScroller: Scroller = new Scroller();
  private readonly tabsController: HdsTabsController = new HdsTabsController();

  aboutToAppear(): void {
    this.notificationRouteListener = (route: NotificationRoute): void => {
      this.handleNotificationRoute(route);
    };
    NotificationRouter.setListener(this.notificationRouteListener);
    this.languageUnsubscribe = AppI18n.subscribe((): void => {
      this.languageTick++;
    });
    this.linkListener = (url: string): void => {
      this.openPairLink(url);
    };
    pairingIntake.subscribe(this.linkListener);
    this.pairedListener = (hostId: string): void => {
      this.loadPairedHosts();
    };
    pairingIntake.subscribePaired(this.pairedListener);
    const pending: string | null = pairingIntake.take();
    if (pending !== null) {
      this.openPairLink(pending);
    }
    this.loadPairedHosts();
  }

  aboutToDisappear(): void {
    if (this.notificationRouteListener !== null) {
      NotificationRouter.clearListener(this.notificationRouteListener);
      this.notificationRouteListener = null;
    }
  }

  private handleNotificationRoute(route: NotificationRoute): void {
    if (this.runtime === null) {
      this.pendingNotificationRoute = route;
      return;
    }
    const host: StoredHostProfile | null = this.hostById(route.hostId);
    if (host === null) {
      this.toast(AppI18n.text('notif_host_missing'));
      return;
    }
    const snapshot = this.runtime.connections.getSnapshot(route.hostId);
    if (snapshot !== null && snapshot.state === HostConnectionState.ONLINE) {
      let worktreeName: string = route.worktreeId;
      const rows: WorktreeRow[] = this.runtime.worktrees.getRows(route.hostId);
      for (let i = 0; i < rows.length; i++) {
        if (rows[i].worktreeId === route.worktreeId) {
          worktreeName = rows[i].displayName.length > 0
            ? rows[i].displayName
            : (rows[i].branch.length > 0 ? rows[i].branch : route.worktreeId);
          break;
        }
      }
      this.pathStack.pushPath({
        name: 'Session',
        param: new SessionParam(route.hostId, route.worktreeId, worktreeName)
      });
    } else {
      this.pathStack.pushPath({
        name: 'HostWorkspaces',
        param: new HostWorkspacesParam(route.hostId)
      });
    }
  }

  private async loadPairedHosts(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      this.runtime = runtime;
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      this.pairedHosts = hosts === null ? [] : hosts;
      this.hostListLoaded = true;
      if (this.connectionListener === null) {
        this.connectionListener = (): void => {
          this.hostStates = runtime.connections.getSnapshots();
          this.checkProtocolBlock();
        };
        runtime.connections.subscribe(this.connectionListener);
      }
      runtime.connections.start(this.pairedHosts);
      this.hostStates = runtime.connections.getSnapshots();
      if (this.worktreeListener === null) {
        this.worktreeListener = (): void => {
          this.refreshWorktreeState(runtime);
        };
        runtime.worktrees.subscribe(this.worktreeListener);
      }
      runtime.worktrees.start(this.pairedHosts);
      this.refreshWorktreeState(runtime);
      this.checkProtocolBlock();
      if (this.pendingNotificationRoute !== null) {
        const route: NotificationRoute = this.pendingNotificationRoute;
        this.pendingNotificationRoute = null;
        this.handleNotificationRoute(route);
      }
    } catch (error) {
      this.pairedHosts = [];
      this.hostListLoaded = true;
    }
  }

  private refreshWorktreeState(runtime: PairingRuntime): void {
    this.worktreeRows = runtime.worktrees.getAllRows();
    this.agentItems = runtime.worktrees.getAgents();
    this.worktreesLoading = runtime.worktrees.isLoading();
    let online: boolean = false;
    for (let i = 0; i < this.hostStates.length; i++) {
      if (this.hostStates[i].state === HostConnectionState.ONLINE) {
        online = true;
        break;
      }
    }
    this.worktreesError = !online && !runtime.worktrees.hasLoadedAny() &&
      this.pairedHosts.length > 0;
  }

  private activeAgents(): WorktreeAgentItem[] {
    const rows: WorktreeAgentItem[] = [];
    for (let i = 0; i < this.agentItems.length; i++) {
      const item: WorktreeAgentItem = this.agentItems[i];
      if (agentNeedsYou(item.agent) || agentIsWorking(item.agent)) {
        rows.push(item);
      }
    }
    rows.sort((a: WorktreeAgentItem, b: WorktreeAgentItem): number => {
      const an: number = agentNeedsYou(a.agent) ? 0 : 1;
      const bn: number = agentNeedsYou(b.agent) ? 0 : 1;
      if (an !== bn) {
        return an - bn;
      }
      const at: number = b.agent.updatedAt ?? b.agent.stateStartedAt ?? 0;
      const bt: number = a.agent.updatedAt ?? a.agent.stateStartedAt ?? 0;
      return at - bt;
    });
    return rows;
  }

  private worktreeCount(hostId: string): number {
    let count: number = 0;
    for (let i = 0; i < this.worktreeRows.length; i++) {
      if (this.worktreeRows[i].hostId === hostId) {
        count += 1;
      }
    }
    return count;
  }

  private activeCount(hostId: string): number {
    let count: number = 0;
    for (let i = 0; i < this.agentItems.length; i++) {
      if (this.agentItems[i].hostId === hostId &&
        (agentNeedsYou(this.agentItems[i].agent) || agentIsWorking(this.agentItems[i].agent))) {
        count += 1;
      }
    }
    return count;
  }

  private needsYouCount(hostId: string): number {
    let count: number = 0;
    for (let i = 0; i < this.agentItems.length; i++) {
      if (this.agentItems[i].hostId === hostId && agentNeedsYou(this.agentItems[i].agent)) {
        count += 1;
      }
    }
    return count;
  }

  private hostName(hostId: string): string {
    const host: StoredHostProfile | null = this.hostById(hostId);
    return host === null ? '' : host.name;
  }

  private checkProtocolBlock(): void {
    for (let i = 0; i < this.hostStates.length; i++) {
      const snapshot: HostConnectionSnapshot = this.hostStates[i];
      if (snapshot.state === HostConnectionState.PROTOCOL_BLOCKED &&
        this.blockPushedFor !== snapshot.hostId) {
        this.blockPushedFor = snapshot.hostId;
        this.pathStack.pushPath({
          name: 'ProtocolBlock',
          param: new ProtocolBlockParam(snapshot.hostId, snapshot.blockKind)
        });
        return;
      }
    }
  }

  private snapshotFor(hostId: string): HostConnectionSnapshot | null {
    for (let i = 0; i < this.hostStates.length; i++) {
      if (this.hostStates[i].hostId === hostId) {
        return this.hostStates[i];
      }
    }
    return null;
  }



  private openPairLink(url: string): void {
    const code: string | null = extractPairingCodeFromUrl(url);
    if (code === null) {
      if (/^orca:\/\/pair/i.test(url)) {
        this.pathStack.pushPath({ name: 'PairConfirm', param: new PairConfirmParam('') });
      }
      return;
    }
    this.pathStack.pushPath({ name: 'PairConfirm', param: new PairConfirmParam(code) });
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 2000 });
    } catch (error) {
      // Toast 失败不影响页面。
    }
  }

  private tabTitle(): string {
    const tab = HOME_TABS[this.activeTab];
    return tab.labelKey.length > 0 ? AppI18n.text(tab.labelKey) : 'Bots';
  }

  private badgeCount(index: number): number {
    if (this.demoState === HomeDemoState.BADGES) {
      if (index === 1) {
        return 3;
      }
      if (index === 2) {
        return 100;
      }
      return 0;
    }
    return index === 2 ? 2 : 0;
  }

  private showFab(): boolean {
    return this.activeTab === 0 &&
      this.hostListLoaded &&
      this.pairedHosts.length > 0;
  }

  private contentBottomPadding(): number {
    return this.materialEnabled ? 100 : 16;
  }

  private navMenuValue(): HdsNavigationMenuContentOptions {
    return {
      value: [
        {
          content: {
            icon: $r('app.media.ic_settings'),
            action: () => {
              this.pathStack.pushPath({ name: 'Settings' });
            }
          }
        }
      ]
    };
  }

  @Builder
  pageMap(name: string, param: Object) {
    if (BuildProfile.DEBUG && name === 'DevTools') {
      DevToolsContent({ pathStack: this.pathStack })
    } else if (name === 'Settings') {
      SettingsContent({ pathStack: this.pathStack })
    } else if (name === 'Appearance') {
      AppearanceContent({ pathStack: this.pathStack })
    } else if (name === 'TerminalSettings') {
      TerminalSettingsContent({ pathStack: this.pathStack })
    } else if (name === 'TerminalKeys') {
      TerminalKeysContent({ pathStack: this.pathStack })
    } else if (name === 'Troubleshoot') {
      TroubleshootContent({ pathStack: this.pathStack })
    } else if (name === 'ConnectionLog') {
      ConnectionLogContent({ pathStack: this.pathStack })
    } else if (name === 'About') {
      AboutContent({ pathStack: this.pathStack })
    } else if (name === 'PairConfirm') {
      PairConfirmContent({
        code: (param as PairConfirmParam).code,
        pathStack: this.pathStack
      })
    } else if (name === 'Onboarding') {
      OnboardingContent({ pathStack: this.pathStack })
    } else if (name === 'PairScan') {
      PairScanContent({ pathStack: this.pathStack })
    } else if (name === 'HostEdit') {
      HostEditContent({
        hostId: (param as HostEditParam).hostId,
        pathStack: this.pathStack
      })
    } else if (name === 'ProtocolBlock') {
      ProtocolBlockContent({
        hostId: (param as ProtocolBlockParam).hostId,
        blockKind: (param as ProtocolBlockParam).blockKind,
        pathStack: this.pathStack
      })
    } else if (name === 'HostWorkspaces') {
      HostWorkspacesContent({
        hostId: (param as HostWorkspacesParam).hostId,
        pathStack: this.pathStack
      })
    } else if (BuildProfile.DEBUG && name === 'TerminalProbe') {
      TerminalProbeContent({ pathStack: this.pathStack })
    } else if (name === 'Session') {
      SessionContent({
        hostId: (param as SessionParam).hostId,
        worktreeId: (param as SessionParam).worktreeId,
        worktreeName: (param as SessionParam).worktreeName,
        debugTextSize: (param as SessionParam).debugTextSize,
        pathStack: this.pathStack
      })
    } else if (BuildProfile.DEBUG && name === 'ProbePage') {
      ProbeContent()
    } else if (BuildProfile.DEBUG && name === 'CryptoProbe') {
      CryptoProbeContent()
    } else if (BuildProfile.DEBUG && name === 'StorageProbe') {
      StorageProbeContent()
    } else if (BuildProfile.DEBUG && name === 'TransportProbe') {
      TransportProbeContent()
    } else if (BuildProfile.DEBUG && name === 'RelayProbe') {
      RelayProbeContent()
    } else if (name === 'NotificationSettings') {
      NotificationSettingsContent({ pathStack: this.pathStack })
    }
  }

  @Builder
  pairSheetBuilder() {
    PairCodeSheet({
      onCancel: () => {
        this.pairSheetVisible = false;
      },
      onPaired: (result: PairingResult) => {
        this.pairSheetVisible = false;
        const target: string = result.status.machineName !== undefined
          ? result.status.machineName
          : result.hostName;
        this.toast(`已连接到 ${target}`);
        this.continueAfterPairing();
      }
    })
  }

  private async continueAfterPairing(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const preference = new SessionViewPreference(runtime.kv);
      if (!(await preference.hasStored())) {
        this.pathStack.pushPath({ name: 'Onboarding' });
      }
    } catch (error) {
      this.pathStack.pushPath({ name: 'Onboarding' });
    }
  }

  @Builder
  materialNavigation() {
    HdsNavigation(this.pathStack) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        HdsTabs({ controller: this.tabsController }) {
          TabContent() {
            Column() {
              ForEach([this.languageTick], (tick: number) => {
                this.tabPage(0)
              }, (tick: number) => `tab0-${tick}`)
            }
            .width('100%')
            .height('100%')
          }.tabBar(this.tabBarItem(0))

          TabContent() {
            Column() {
              ForEach([this.languageTick], (tick: number) => {
                this.tabPage(1)
              }, (tick: number) => `tab1-${tick}`)
            }
            .width('100%')
            .height('100%')
          }.tabBar(this.tabBarItem(1))

          TabContent() {
            Column() {
              ForEach([this.languageTick], (tick: number) => {
                this.tabPage(2)
              }, (tick: number) => `tab2-${tick}`)
            }
            .width('100%')
            .height('100%')
          }.tabBar(this.tabBarItem(2))

          TabContent() {
            Column() {
              ForEach([this.languageTick], (tick: number) => {
                this.tabPage(3)
              }, (tick: number) => `tab3-${tick}`)
            }
            .width('100%')
            .height('100%')
          }.tabBar(this.tabBarItem(3))

          TabContent() {
            Column() {
              ForEach([this.languageTick], (tick: number) => {
                this.tabPage(4)
              }, (tick: number) => `tab4-${tick}`)
            }
            .width('100%')
            .height('100%')
          }.tabBar(this.tabBarItem(4))
        }
        .scrollable(false)
        .barOverlap(true)
        .barPosition(BarPosition.End)
        .barHeight(64)
        .barFloatingStyle({
          barSideMargin: 12,
          barBottomMargin: 0,
          adaptToHandedness: true,
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        })
        .onChange((index: number) => {
          this.activeTab = index;
        })
        .onAttach(() => {
          try {
            this.tabsController.preloadItems([0, 1, 2, 3, 4]);
          } catch (error) {
            // 预加载失败不阻断首屏。
          }
        })
        .width('100%')
        .height('100%')

        if (this.showFab()) {
          this.fabButton(true)
        }
      }
      .width('100%')
      .height('100%')
    }
    .mode(NavigationMode.Stack)
    .hideBackButton(true)
    .titleMode(HdsNavigationTitleMode.MINI)
    .titleBar({
      content: {
        title: {
          mainTitle: this.tabTitle(),
          mainTitleSize: TitleSize.TITLE_ML
        },
        menu: this.navMenuValue(),
        divider: {
          showType: DividerShowType.ON
        }
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: true,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: $r('app.color.bg_base')
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('app.color.text_primary')
            },
            menuStyle: {
              iconColor: $r('app.color.text_primary'),
              backgroundColor: $r('app.color.bg_base')
            },
            dividerStyle: {
              dividerColor: $r('app.color.border_subtle')
            }
          }
        },
        scrollEffectStyle: {
          backgroundStyle: {
            backgroundColor: $r('app.color.bg_base')
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('app.color.text_primary')
            },
            menuStyle: {
              iconColor: $r('app.color.text_primary'),
              backgroundColor: $r('app.color.bg_base')
            },
            dividerStyle: {
              dividerColor: $r('app.color.border_subtle')
            }
          }
        },
        systemMaterialEffect: {
          materialType: hdsMaterial.MaterialType.ADAPTIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        }
      }
    })
    .bindToScrollable([this.homeScroller])
    .navDestination(this.pageMap)
    .backgroundColor($r('app.color.bg_base'))
    .width('100%')
    .height('100%')
  }

  @Builder
  flatNavigation() {
    HdsNavigation(this.pathStack) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Column() {
            ForEach([this.languageTick], (tick: number) => {
              this.tabPage(this.activeTab)
            }, (tick: number) => `flat-${this.activeTab}-${tick}`)
          }
          .layoutWeight(1)
          .width('100%')

          this.flatTabBar()
        }
        .width('100%')
        .height('100%')

        if (this.showFab()) {
          this.fabButton(false)
        }
      }
      .width('100%')
      .height('100%')
    }
    .mode(NavigationMode.Stack)
    .hideBackButton(true)
    .titleMode(HdsNavigationTitleMode.MINI)
    .titleBar({
      content: {
        title: {
          mainTitle: this.tabTitle(),
          mainTitleSize: TitleSize.TITLE_ML
        },
        menu: this.navMenuValue(),
        divider: {
          showType: DividerShowType.ON
        }
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: false,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR
        },
        originalStyle: {
          backgroundStyle: {
            backgroundColor: $r('app.color.bg_base')
          },
          contentStyle: {
            titleStyle: {
              mainTitleColor: $r('app.color.text_primary')
            },
            menuStyle: {
              iconColor: $r('app.color.text_primary'),
              backgroundColor: $r('app.color.bg_base')
            },
            dividerStyle: {
              dividerColor: $r('app.color.border_subtle')
            }
          }
        }
      }
    })
    .navDestination(this.pageMap)
    .backgroundColor($r('app.color.bg_base'))
    .width('100%')
    .height('100%')
  }

  @Builder
  flatTabBar() {
    Column() {
      Divider()
        .strokeWidth(1)
        .color($r('app.color.border_subtle'))
      Row() {
        ForEach(HOME_TABS, (tab: HomeTabDef, index: number) => {
          Column() {
            this.tabBarItem(index)
          }
          .layoutWeight(1)
        }, (tab: HomeTabDef) => `${tab.id}-${this.languageTick}`)
      }
      .height(64)
      .width('100%')
      .padding({ left: 12, right: 12 })
      .backgroundColor($r('app.color.bg_base'))
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_base'))
  }

  private tabLabel(index: number): string {
    return HOME_TABS[index].labelKey.length > 0
      ? AppI18n.text(HOME_TABS[index].labelKey)
      : 'Bots';
  }

  @Builder
  tabBarItem(index: number) {
    Column({ space: 4 }) {
      Stack({ alignContent: Alignment.Center }) {
        OrcaTabIcon({
          kind: HOME_TABS[index].id,
          active: this.activeTab === index
        })
        if (this.badgeCount(index) > 0) {
          this.tabBadge(this.badgeCount(index))
        }
      }
      .width(34)
      .height(30)

      Text(this.tabLabel(index))
        .fontSize(this.tabLabel(index).length > 8 ? 10 : $r('app.float.text_caption_size'))
        .fontWeight($r('app.float.text_caption_weight'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(this.activeTab === index
          ? $r('app.color.text_primary')
          : $r('app.color.text_muted'))
    }
    .width('100%')
    .height(52)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.activeTab === index
      ? $r('app.color.translucent_fill')
      : Color.Transparent)
    .borderRadius($r('app.float.radius_pill'))
  }

  @Builder
  tabBadge(count: number) {
    Text(count > 99 ? '99+' : `${count}`)
      .fontSize($r('app.float.text_caption_size'))
      .fontWeight($r('app.float.text_caption_weight'))
      .fontColor($r('app.color.on_status_amber'))
      .height(17)
      .constraintSize({ minWidth: 17 })
      .padding({ left: 4, right: 4 })
      .textAlign(TextAlign.Center)
      .backgroundColor($r('app.color.status_amber'))
      .borderRadius($r('app.float.radius_pill'))
      .offset({ x: 11, y: -11 })
  }

  @Builder
  fabButton(materialLayout: boolean) {
    Button() {
      SymbolGlyph($r('sys.symbol.plus'))
        .fontSize(24)
        .fontColor([$r('app.color.on_create_action_fill')])
    }
    .width($r('app.float.fab_size'))
    .height($r('app.float.fab_size'))
    .padding(0)
    .borderRadius($r('app.float.radius_pill'))
    .backgroundColor($r('app.color.create_action_fill'))
    .margin({
      right: 18,
      bottom: 76
    })
    .onClick(() => {
      this.toast(AppI18n.text('m3_004'));
    })
  }

  build() {
    Stack() {
      if (this.materialEnabled) {
        this.materialNavigation()
      } else {
        this.flatNavigation()
      }
      if (this.removeHostId.length > 0) {
        this.removeHostDialog()
      }
    }
    .width(FORCE_WIDTH_320 ? 320 : '100%')
    .height('100%')
    .bindSheet(this.pairSheetVisible, this.pairSheetBuilder(), {
      height: 300,
      showClose: false,
      dragBar: false,
      backgroundColor: Color.Transparent,
      onDisappear: () => {
        this.pairSheetVisible = false;
      }
    })
  }

  @Builder
  tabPage(index: number) {
    Column() {
      if (index === 0) {
        this.feedPage()
      } else if (index === 2) {
        AgentsTabContent({
          agents: this.agentItems,
          hosts: this.pairedHosts,
          loading: this.worktreesLoading,
          error: this.worktreesError,
          bottomInset: this.materialEnabled ? 84 : 72,
          pathStack: this.pathStack
        })
      } else {
        this.placeholderPage(this.tabLabel(index))
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: 56 })
  }

  @Builder
  feedPage() {
    if (!this.hostListLoaded) {
      this.loadingState()
    } else if (this.pairedHosts.length === 0) {
      this.emptyState()
    } else {
      this.feedList()
    }
  }

  @Builder
  feedList() {
    Scroll(this.homeScroller) {
      Column({ space: 0 }) {
        if (this.demoState === HomeDemoState.ERROR) {
          this.reconnectBanner()
        }

        if (this.activeAgents().length > 0) {
          this.sectionHeader(AppI18n.text('m3_005'), `${this.activeAgents().length}`, AppI18n.text('m3_006'))

          Column() {
            ForEach(this.activeAgents().slice(0, 3), (item: WorktreeAgentItem, index: number) => {
              this.feedAgentRow(item)
              if (index < Math.min(this.activeAgents().length, 3) - 1) {
                Divider()
                  .strokeWidth(1)
                  .color($r('app.color.border_subtle'))
                  .margin({ left: 16, right: 16 })
              }
            }, (item: WorktreeAgentItem) => `${item.hostId}:${item.agent.paneKey}`)
          }
          .width('100%')
          .backgroundColor($r('app.color.bg_panel'))
          .borderRadius($r('app.float.radius_surface'))
          .border({ width: 1, color: $r('app.color.border_subtle') })
          .clip(true)
        }

        this.sectionHeader(AppI18n.text('m3_007'), '', '')

        Column() {
          ForEach(this.pairedHosts, (host: StoredHostProfile, index: number) => {
            this.realHostRow(host)
            if (index < this.pairedHosts.length - 1) {
              Divider()
                .strokeWidth(1)
                .color($r('app.color.border_subtle'))
                .margin({ left: 16, right: 16 })
            }
          }, (host: StoredHostProfile) => host.id)

          Divider()
            .strokeWidth(1)
            .color($r('app.color.border_subtle'))
            .margin({ left: 16, right: 16 })

          this.addHostRow()
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .clip(true)

        this.taskCard()

        Blank().height(this.contentBottomPadding())
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
  }

  @Builder
  sectionHeader(title: string, count: string, action: string) {
    Row({ space: 6 }) {
      Text(title)
        .fontSize($r('app.float.text_headline_size'))
        .fontWeight($r('app.float.text_headline_weight'))
        .fontColor($r('app.color.text_primary'))
      if (count.length > 0) {
        Text(count)
          .fontSize($r('app.float.text_headline_size'))
          .fontWeight($r('app.float.text_headline_weight'))
          .fontColor($r('app.color.text_secondary'))
      }
      Blank()
      if (action.length > 0) {
        Text(action)
          .fontSize($r('app.float.text_body_small_size'))
          .fontWeight(500)
          .fontColor($r('app.color.accent_blue'))
          .onClick(() => {
            this.activeTab = 2;
            this.tabsController.changeIndex(2);
          })
      }
    }
    .width('100%')
    .height(44)
    .margin({ top: 4, bottom: 6 })
  }

  @Builder
  agentRow(agent: DemoAgent) {
    Row({ space: 12 }) {
      this.agentStatusIcon(agent)

      Column({ space: 4 }) {
        Row({ space: 6 }) {
          Text(agent.title)
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (agent.needsYou) {
            Text(AppI18n.text('m3_008'))
              .fontSize($r('app.float.text_caption_size'))
              .fontWeight($r('app.float.text_caption_weight'))
              .fontColor($r('app.color.agent_question_text'))
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .backgroundColor($r('app.color.agent_question_tint'))
              .borderRadius($r('app.float.radius_pill'))
          }
          Text(agent.time)
            .fontSize($r('app.float.text_meta_size'))
            .fontWeight($r('app.float.text_meta_weight'))
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')

        Row() {
          if (agent.statusLabel.length > 0) {
            Text(agent.statusLabel)
              .fontSize($r('app.float.text_body_small_size'))
              .fontWeight(500)
              .fontColor($r('app.color.agent_question_text'))
              .maxLines(1)
            Text(' · ')
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
          }
          Text(agent.subtitle)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')

        Row({ space: 4 }) {
          Row({ space: 4 }) {
            Text(agent.metaKind)
              .fontSize($r('app.float.text_caption_size'))
              .fontWeight($r('app.float.text_caption_weight'))
              .fontColor($r('app.color.text_muted'))
            Text(`${agent.metaWorktree} · ${agent.metaRepo}`)
              .fontSize($r('app.float.text_caption_size'))
              .fontWeight($r('app.float.text_caption_weight'))
              .fontColor($r('app.color.text_muted'))
          }
          .padding({ left: 6, right: 8, top: 3, bottom: 3 })
          .backgroundColor($r('app.color.bg_raised'))
          .borderRadius($r('app.float.radius_pill'))

          Blank()

          if (agent.needsYou) {
            SymbolGlyph($r('sys.symbol.bell_fill'))
              .fontSize(16)
              .fontColor([$r('app.color.status_amber')])
          }
        }
        .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  agentStatusIcon(agent: DemoAgent) {
    Image(agent.needsYou ? $r('app.media.ic_agent_need_you') : $r('app.media.ic_agent_working'))
      .width(20)
      .height(20)
      .margin({ top: 2 })
  }

  @Builder
  hostRow(host: DemoHost) {
    Row({ space: 12 }) {
      Circle({ width: $r('app.float.agent_dot_size'), height: $r('app.float.agent_dot_size') })
        .fill(host.online ? $r('app.color.status_green') : $r('app.color.status_red'))

      Column({ space: 2 }) {
        Text(host.name)
          .fontSize($r('app.float.text_headline_size'))
          .fontWeight($r('app.float.text_headline_weight'))
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
        Text() {
          if (host.statusPrefix.length > 0) {
            Span(host.statusPrefix)
              .fontColor($r('app.color.status_red'))
          }
          Span(host.detailSuffix)
            .fontColor($r('app.color.text_secondary'))
        }
        .fontSize($r('app.float.text_body_small_size'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (host.badge > 0) {
        Text(`${host.badge}`)
          .fontSize($r('app.float.text_meta_size'))
          .fontWeight($r('app.float.text_caption_weight'))
          .fontColor($r('app.color.on_status_amber'))
          .height(22)
          .constraintSize({ minWidth: 22 })
          .padding({ left: 5, right: 5 })
          .textAlign(TextAlign.Center)
          .backgroundColor($r('app.color.status_amber'))
          .borderRadius($r('app.float.radius_pill'))
      }

      Image($r('app.media.ic_chevron_right')).width(16).height(16)
    }
    .width('100%')
    .height(68)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      this.toast(AppI18n.text('m3_009'));
    })
  }

  private hostById(hostId: string): StoredHostProfile | null {
    for (let i = 0; i < this.pairedHosts.length; i++) {
      if (this.pairedHosts[i].id === hostId) {
        return this.pairedHosts[i];
      }
    }
    return null;
  }

  private hostStateColor(hostId: string): ResourceColor {
    const snapshot: HostConnectionSnapshot | null = this.snapshotFor(hostId);
    if (snapshot === null) {
      return $r('app.color.text_muted');
    }
    if (snapshot.state === HostConnectionState.ONLINE) {
      return $r('app.color.status_green');
    }
    if (snapshot.state === HostConnectionState.CONNECTING) {
      return $r('app.color.status_amber');
    }
    if (snapshot.state === HostConnectionState.PROTOCOL_BLOCKED) {
      return $r('app.color.status_amber');
    }
    if (snapshot.state === HostConnectionState.AUTH_FAILED ||
      snapshot.state === HostConnectionState.ERROR) {
      return $r('app.color.status_red');
    }
    return $r('app.color.text_muted');
  }

  private hostStateText(host: StoredHostProfile): string {
    const snapshot: HostConnectionSnapshot | null = this.snapshotFor(host.id);
    if (snapshot === null || snapshot.state === HostConnectionState.OFFLINE) {
      return AppI18n.text('m3d_offline_endpoint', displayHostEndpoint(host.endpoint));
    }
    if (snapshot.state === HostConnectionState.CONNECTING) {
      return AppI18n.text('m3_010');
    }
    if (snapshot.state === HostConnectionState.ONLINE) {
      const platform: string = snapshot.hostPlatform !== undefined
        ? ` · ${snapshot.hostPlatform}`
        : '';
      return AppI18n.text('m3d_host_summary', this.worktreeCount(host.id), this.activeCount(host.id), platform);
    }
    if (snapshot.state === HostConnectionState.PROTOCOL_BLOCKED) {
      return AppI18n.text('m3_011');
    }
    if (snapshot.state === HostConnectionState.AUTH_FAILED) {
      return AppI18n.text('m3_012');
    }
    return AppI18n.text('m3_013');
  }

  private openHost(host: StoredHostProfile): void {
    const snapshot: HostConnectionSnapshot | null = this.snapshotFor(host.id);
    if (snapshot !== null && snapshot.state === HostConnectionState.PROTOCOL_BLOCKED) {
      this.pathStack.pushPath({
        name: 'ProtocolBlock',
        param: new ProtocolBlockParam(host.id, snapshot.blockKind)
      });
      return;
    }
    if (snapshot !== null && snapshot.state === HostConnectionState.ONLINE) {
      this.pathStack.pushPath({
        name: 'HostWorkspaces',
        param: new HostWorkspacesParam(host.id)
      });
      return;
    }
    if (this.runtime !== null) {
      this.runtime.connections.reconnect(host.id);
    }
  }

  private menuHostName(): string {
    const host: StoredHostProfile | null = this.hostById(this.menuHostId);
    return host === null ? '' : host.name;
  }

  private menuHostEndpoint(): string {
    const host: StoredHostProfile | null = this.hostById(this.menuHostId);
    if (host === null) {
      return '';
    }
    const endpoint: string = displayHostEndpoint(host.endpoint);
    const snapshot = this.runtime === null ? null : this.runtime.connections.getSnapshot(host.id);
    if (snapshot !== null && snapshot.path.length > 0) {
      return `${connectionPathLabel(snapshot.path)} · ${endpoint}`;
    }
    return endpoint;
  }

  private removeHostName(): string {
    const host: StoredHostProfile | null = this.hostById(this.removeHostId);
    return host === null ? AppI18n.text('m3_014') : host.name;
  }

  private editHost(): void {
    if (this.menuHostId.length === 0) {
      return;
    }
    this.pathStack.pushPath({ name: 'HostEdit', param: new HostEditParam(this.menuHostId) });
  }

  private async removeHost(): Promise<void> {
    const hostId: string = this.removeHostId;
    if (hostId.length === 0 || this.runtime === null) {
      return;
    }
    try {
      this.runtime.connections.remove(hostId);
      await removeHostWithIntent(this.runtime.kv, this.runtime.hosts, hostId, this.runtime.relay);
      await this.runtime.notifications.onHostRemoved(hostId);
      const hosts: StoredHostProfile[] | null = await this.runtime.hosts.loadHosts();
      this.pairedHosts = hosts === null ? [] : hosts;
      this.hostStates = this.runtime.connections.getSnapshots();
      this.removeHostId = '';
      pairingIntake.notifyPaired(hostId);
      this.toast(AppI18n.text('m3_015'));
    } catch (error) {
      this.removeHostId = '';
      this.toast(AppI18n.text('m3_016'));
    }
  }

  @Builder
  hostMenuItem(icon: Resource, label: string, danger: boolean, action: () => void) {
    Row({ space: 12 }) {
      SymbolGlyph(icon)
        .fontSize(18)
        .fontColor([danger ? $r('app.color.status_red') : $r('app.color.text_primary')])
      Text(label)
        .fontSize($r('app.float.text_body_large_size'))
        .fontColor(danger ? $r('app.color.status_red') : $r('app.color.text_primary'))
      Blank()
    }
    .width('100%')
    .height(44)
    .padding({ left: 12, right: 12 })
    .borderRadius($r('app.float.radius_surface'))
    .onClick(action)
  }

  @Builder
  hostMenu() {
    Column() {
      Column({ space: 2 }) {
        Text(this.menuHostName())
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.menuHostEndpoint())
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12, bottom: 8 })
      .alignItems(HorizontalAlign.Start)

      Divider().strokeWidth(1).color($r('app.color.border_subtle'))

      this.hostMenuItem($r('sys.symbol.arrow_clockwise'), AppI18n.text('m3_017'), false, () => {
        if (this.runtime !== null) {
          this.runtime.connections.reconnect(this.menuHostId);
        }
      })
      this.hostMenuItem($r('sys.symbol.xmark'), AppI18n.text('m3_018'), false, () => {
        if (this.runtime !== null) {
          this.runtime.connections.disconnect(this.menuHostId);
        }
      })
      this.hostMenuItem($r('sys.symbol.wifi'), AppI18n.text('m3_019'), false, () => {
        this.toast(AppI18n.text('m3_020'));
      })
      this.hostMenuItem($r('sys.symbol.chevron_right'), AppI18n.text('m3_021'), false, () => {
        this.editHost();
      })
      this.hostMenuItem($r('sys.symbol.trash'), AppI18n.text('m3_022'), true, () => {
        this.removeHostId = this.menuHostId;
      })
    }
    .width(260)
    .padding(8)
    .backgroundColor($r('app.color.sheet_surface'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  removeHostDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.removeHostId = '';
        })

      Column({ space: 12 }) {
        Text(AppI18n.text('m3_023'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Text(AppI18n.text('m3d_remove_confirm', this.removeHostName()))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_024'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.removeHostId = '';
            })
          Button(AppI18n.text('m3_022'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.on_status_red'))
            .backgroundColor($r('app.color.status_red'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.removeHost();
            })
        }
        .margin({ top: 8 })
      }
      .width('84%')
      .padding(20)
      .backgroundColor($r('app.color.sheet_surface'))
      .borderRadius($r('app.float.radius_floating'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  realHostRow(host: StoredHostProfile) {
    Row({ space: 12 }) {
      Column()
        .width(8)
        .height(8)
        .borderRadius($r('app.float.radius_pill'))
        .backgroundColor(this.hostStateColor(host.id))

      Column({ space: 2 }) {
        Text(host.name)
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(500)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.hostStateText(host))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.needsYouCount(host.id) > 0) {
        Text(`${this.needsYouCount(host.id)}`)
          .fontSize($r('app.float.text_meta_size'))
          .fontWeight($r('app.float.text_caption_weight'))
          .fontColor($r('app.color.on_status_amber'))
          .height(22)
          .constraintSize({ minWidth: 22 })
          .padding({ left: 5, right: 5 })
          .textAlign(TextAlign.Center)
          .backgroundColor($r('app.color.status_amber'))
          .borderRadius($r('app.float.radius_pill'))
      }

      Image($r('app.media.ic_chevron_right')).width(16).height(16)
    }
    .width('100%')
    .height(68)
    .padding({ left: 16, right: 16 })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.menuHostId = host.id;
      }
    })
    .bindContextMenu(this.hostMenu, ResponseType.LongPress)
    .onClick(() => {
      this.openHost(host);
    })
  }

  @Builder
  feedAgentRow(item: WorktreeAgentItem) {
    Row({ space: 12 }) {
      if (agentNeedsYou(item.agent)) {
        Image($r('app.media.ic_agent_need_you')).width(20).height(20).objectFit(ImageFit.Contain)
      } else {
        Image($r('app.media.ic_agent_working')).width(20).height(20).objectFit(ImageFit.Contain)
      }

      Column({ space: 3 }) {
        Row() {
          Text(agentTitle(item.agent))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (agentNeedsYou(item.agent)) {
            Text(AppI18n.text('m3_008'))
              .fontSize($r('app.float.text_meta_size'))
              .fontColor($r('app.color.agent_question_text'))
              .backgroundColor($r('app.color.agent_question_tint'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius($r('app.float.radius_pill'))
              .margin({ left: 8 })
          }
          Text(formatRelativeTime(item.agent.updatedAt ?? item.agent.stateStartedAt,
            this.runtime === null ? 0 : this.runtime.worktrees.nowMs()))
            .fontSize($r('app.float.text_meta_size'))
            .fontColor($r('app.color.text_muted'))
            .margin({ left: 8 })
        }
        .width('100%')
        Text(agentDetail(item.agent))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${item.agent.agentType} · ${item.workspaceName}`)
          .fontSize($r('app.float.text_meta_size'))
          .fontColor($r('app.color.text_muted'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => {
      this.pathStack.pushPath({
        name: 'HostWorkspaces',
        param: new HostWorkspacesParam(item.hostId)
      });
    })
  }

  @Builder
  addHostRow() {
    Row({ space: 12 }) {
      SymbolGlyph($r('sys.symbol.plus'))
        .fontSize(16)
        .fontColor([$r('app.color.accent_blue')])
      Text(AppI18n.text('m3_025'))
        .fontSize($r('app.float.text_body_large_size'))
        .fontWeight(500)
        .fontColor($r('app.color.accent_blue'))
      Blank()
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      this.pathStack.pushPath({ name: 'PairScan' });
    })
  }

  @Builder
  taskCard() {
    Row({ space: 12 }) {
      Image($r('app.media.ic_task')).width(20).height(20)

      Text(AppI18n.text('m3_026'))
        .fontSize($r('app.float.text_body_large_size'))
        .fontWeight(500)
        .fontColor($r('app.color.text_primary'))
      Blank()
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .margin({ top: 16 })
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
    .border({ width: 1, color: $r('app.color.border_subtle') })
  }

  @Builder
  reconnectBanner() {
    Row({ space: 12 }) {
      Image($r('app.media.ic_wifi')).width(20).height(20)
      Column({ space: 2 }) {
        Text(AppI18n.text('m3_027'))
          .fontSize($r('app.float.text_body_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Text(AppI18n.text('m3_028'))
          .fontSize($r('app.float.text_meta_size'))
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(AppI18n.text('m3_029'))
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.accent_blue'))
        .onClick(() => {
          this.toast(AppI18n.text('m3_030'));
        })
    }
    .width('100%')
    .padding(12)
    .margin({ top: 4, bottom: 8 })
    .backgroundColor($r('app.color.status_amber_tint'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  loadingState() {
    Scroll() {
      Column() {
        Row() {
          Column()
            .width(80)
            .height(16)
            .borderRadius(8)
            .backgroundColor($r('app.color.bg_raised'))
        }
        .height(44)
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Column() {
          this.skeletonRow()
          Divider().strokeWidth(1).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          this.skeletonRow()
          Divider().strokeWidth(1).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          this.skeletonRow()
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .clip(true)

        Row() {
          Column()
            .width(56)
            .height(16)
            .borderRadius(8)
            .backgroundColor($r('app.color.bg_raised'))
        }
        .height(44)
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 8 })

        Column() {
          this.skeletonRow()
          Divider().strokeWidth(1).color($r('app.color.border_subtle')).margin({ left: 16, right: 16 })
          this.skeletonRow()
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .clip(true)

        Blank().height(this.contentBottomPadding())
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .padding({ left: 16, right: 16, top: 12 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
  }

  @Builder
  skeletonRow() {
    Row({ space: 12 }) {
      Circle({ width: 16, height: 16 })
        .fill($r('app.color.bg_raised'))
        .margin({ top: 2 })
      Column({ space: 8 }) {
        Column()
          .width('72%')
          .height(12)
          .borderRadius(6)
          .backgroundColor($r('app.color.bg_raised'))
        Column()
          .width('46%')
          .height(12)
          .borderRadius(6)
          .backgroundColor($r('app.color.bg_raised'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  emptyState() {
    Column() {
      Blank()

      Image($r('app.media.ic_laptop')).width(40).height(40)

      Text(AppI18n.text('m3_031'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight($r('app.float.text_title_weight'))
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 16 })

      Text(AppI18n.text('m3_032'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .margin({ top: 8, left: 24, right: 24 })

      Blank()

      Button() {
        Row({ space: 8 }) {
          Image($r('app.media.ic_scan')).width(18).height(18)
          Text(AppI18n.text('m3_033'))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.bg_base'))
        }
      }
      .width('100%')
      .height(48)
      .padding(0)
      .backgroundColor($r('app.color.surface_bright'))
      .borderRadius($r('app.float.radius_control'))
      .onClick(() => {
        this.pathStack.pushPath({ name: 'PairScan' });
      })

      Row({ space: 8 }) {
        Image($r('app.media.ic_clipboard')).width(18).height(18)
        Text(AppI18n.text('m3_034'))
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(500)
          .fontColor($r('app.color.text_secondary'))
      }
      .height(48)
      .margin({ top: 8 })
      .onClick(() => {
        this.pairSheetVisible = true;
      })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, bottom: this.contentBottomPadding() })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  placeholderPage(title: string) {
    Column({ space: 8 }) {
      Text(title)
        .fontSize($r('app.float.text_title_size'))
        .fontWeight($r('app.float.text_title_weight'))
        .fontColor($r('app.color.text_primary'))
      Text(AppI18n.text('m3_035'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.bg_base'))
  }
}
