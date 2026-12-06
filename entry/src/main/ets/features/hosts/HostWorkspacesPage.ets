/**
 * B1-10 主机工作区页（M1-06）。
 * worktree.ps 行按固定/进行中/评审中分组；搜索；底部工具栏。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import {
  HdsNavDestination,
  HdsNavigationMenuContentOptions,
  HdsNavDestinationTitleMode,
  ScrollEffectType,
  hdsMaterial
} from '@kit.UIDesignKit';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { getPairingRuntime, PairingRuntime } from '../pairing/PairingRuntime';
import { HostConnectionState } from './HostConnectionManager';
import { SessionParam } from '../terminal/SessionPage';
import {
  WorktreeRow,
  agentNeedsYou,
  agentIsWorking,
  formatRelativeTime,
  worktreeGroup,
  worktreeIsActive,
  worktreeNeedsYou
} from '../worktrees/WorktreeModels';

export class HostWorkspacesParam {
  hostId: string = '';

  constructor(hostId: string) {
    this.hostId = hostId;
  }
}

@ComponentV2
export struct HostWorkspacesContent {
  @Param hostId: string = '';
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local hostName: string = '';
  @Local hostState: HostConnectionState = HostConnectionState.OFFLINE;
  @Local rows: WorktreeRow[] = [];
  @Local loading: boolean = true;
  @Local query: string = '';
  private runtime: PairingRuntime | null = null;
  private listener: (() => void) | null = null;

  aboutToAppear(): void {
    this.load();
  }

  aboutToDisappear(): void {
    if (this.runtime !== null && this.listener !== null) {
      this.runtime.worktrees.unsubscribe(this.listener);
      this.listener = null;
    }
  }

  private async load(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      this.runtime = runtime;
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts !== null) {
        for (let i = 0; i < hosts.length; i++) {
          if (hosts[i].id === this.hostId) {
            this.hostName = hosts[i].name;
            break;
          }
        }
      }
      this.listener = (): void => {
        this.rows = runtime.worktrees.getRows(this.hostId);
        this.loading = runtime.worktrees.isLoading();
        const snapshot = runtime.connections.getSnapshot(this.hostId);
        if (snapshot !== null) {
          this.hostState = snapshot.state;
        }
      };
      runtime.worktrees.subscribe(this.listener);
      this.rows = runtime.worktrees.getRows(this.hostId);
      this.loading = runtime.worktrees.isLoading();
      const snapshot = runtime.connections.getSnapshot(this.hostId);
      if (snapshot !== null) {
        this.hostState = snapshot.state;
      }
      runtime.worktrees.refresh();
    } catch (error) {
      this.loading = false;
    }
  }

  private filteredRows(): WorktreeRow[] {
    const query: string = this.query.trim().toLowerCase();
    if (query.length === 0) {
      return this.rows;
    }
    return this.rows.filter((row: WorktreeRow): boolean => {
      const haystack: string = `${row.displayName} ${row.branch} ${row.repo} ${row.preview}`.toLowerCase();
      return haystack.indexOf(query) >= 0;
    });
  }

  private groupRows(group: string): WorktreeRow[] {
    return this.filteredRows().filter((row: WorktreeRow): boolean => worktreeGroup(row) === group);
  }

  private stateLabel(): string {
    if (this.hostState === HostConnectionState.ONLINE) {
      return AppI18n.text('hosts_state_connected');
    }
    if (this.hostState === HostConnectionState.CONNECTING) {
      return AppI18n.text('hosts_state_connecting');
    }
    if (this.hostState === HostConnectionState.AUTH_FAILED) {
      return AppI18n.text('hosts_state_auth_failed');
    }
    if (this.hostState === HostConnectionState.PROTOCOL_BLOCKED) {
      return AppI18n.text('hosts_state_update');
    }
    return AppI18n.text('hosts_state_offline');
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 2000 });
    } catch (error) {
      // Toast 失败不影响页面。
    }
  }

  private openWorktree(row: WorktreeRow): void {
    this.pathStack.pushPath({
      name: 'Session',
      param: new SessionParam(this.hostId, row.worktreeId, row.displayName)
    });
  }

  private menuOptions(): HdsNavigationMenuContentOptions {
    return {
      value: [
        {
          content: {
            icon: $r('app.media.ic_more'),
            action: () => {
              this.toast(AppI18n.text('hosts_host_options_later'));
            }
          }
        }
      ]
    };
  }

  @Builder
  banner() {
    if (this.hostState === HostConnectionState.AUTH_FAILED) {
      Row({ space: 8 }) {
        Text(AppI18n.text('hosts_pair_invalid'))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.status_red'))
        Blank()
        Text(AppI18n.text('hosts_back_list'))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.accent_blue'))
          .onClick(() => {
            this.pathStack.clear();
          })
      }
      .width('100%')
      .padding(12)
      .backgroundColor($r('app.color.bg_raised'))
      .borderRadius($r('app.float.radius_surface'))
      .margin({ bottom: 8 })
    } else if (this.hostState === HostConnectionState.ERROR ||
      this.hostState === HostConnectionState.OFFLINE) {
      Row({ space: 8 }) {
        Text(AppI18n.text('hosts_reconnecting'))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text(AppI18n.text('hosts_retry'))
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.accent_blue'))
          .onClick(() => {
            if (this.runtime !== null) {
              this.runtime.connections.reconnect(this.hostId);
            }
          })
      }
      .width('100%')
      .padding(12)
      .backgroundColor($r('app.color.status_amber_tint'))
      .borderRadius($r('app.float.radius_surface'))
      .margin({ bottom: 8 })
    }
  }

  @Builder
  worktreeRow(row: WorktreeRow) {
    Row({ space: 12 }) {
      if (worktreeNeedsYou(row)) {
        Image($r('app.media.ic_agent_need_you')).width(20).height(20).objectFit(ImageFit.Contain)
      } else if (worktreeIsActive(row)) {
        Image($r('app.media.ic_agent_working')).width(20).height(20).objectFit(ImageFit.Contain)
      } else {
        Column()
          .width(8)
          .height(8)
          .borderRadius($r('app.float.radius_pill'))
          .backgroundColor($r('app.color.text_muted'))
      }

      Column({ space: 3 }) {
        Row() {
          Text(row.displayName)
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (worktreeNeedsYou(row)) {
            Text(AppI18n.text('hosts_needs_you'))
              .fontSize($r('app.float.text_meta_size'))
              .fontColor($r('app.color.agent_question_text'))
              .backgroundColor($r('app.color.agent_question_tint'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius($r('app.float.radius_pill'))
              .margin({ left: 8 })
          }
          Text(formatRelativeTime(row.lastOutputAt, this.runtime === null ? 0 : this.runtime.worktrees.nowMs()))
            .fontSize($r('app.float.text_meta_size'))
            .fontColor($r('app.color.text_muted'))
            .margin({ left: 8 })
        }
        .width('100%')

        Text(row.linkedPR !== undefined
          ? `${row.branch} · PR #${row.linkedPR.number}`
          : row.branch)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (row.preview.length > 0) {
          Text(row.preview.startsWith('$') ? row.preview : `$ ${row.preview}`)
            .fontSize($r('app.float.text_meta_size'))
            .fontColor($r('app.color.text_muted'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    .onClick(() => {
      this.openWorktree(row);
    })
  }

  @Builder
  section(title: string, group: string) {
    if (this.groupRows(group).length > 0) {
      Column() {
        Row() {
          Text(title)
            .fontSize($r('app.float.text_headline_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
          Text(`${this.groupRows(group).length}`)
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_secondary'))
            .margin({ left: 6 })
          Blank()
        }
        .width('100%')
        .height(44)

        Column() {
          ForEach(this.groupRows(group), (row: WorktreeRow, index: number) => {
            this.worktreeRow(row)
            if (index < this.groupRows(group).length - 1) {
              Divider()
                .strokeWidth(1)
                .color($r('app.color.border_subtle'))
                .margin({ left: 16, right: 16 })
            }
          }, (row: WorktreeRow) => `${row.hostId}:${row.worktreeId}`)
        }
        .width('100%')
        .backgroundColor($r('app.color.bg_panel'))
        .borderRadius($r('app.float.radius_surface'))
        .border({ width: 1, color: $r('app.color.border_subtle') })
        .clip(true)
      }
      .width('100%')
      .margin({ bottom: 8 })
    }
  }

  @Builder
  emptyView() {
    Column({ space: 8 }) {
      Text(this.query.trim().length > 0 ? AppI18n.text('hosts_no_matching') : AppI18n.text('hosts_no_workspaces'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
      Text(this.query.trim().length > 0 ? AppI18n.text('hosts_change_keyword') : AppI18n.text('hosts_open_workspace_hint'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  bottomBar() {
    Row({ space: 8 }) {
      Stack({ alignContent: Alignment.Center }) {
        Image($r('app.media.ic_filter')).width(20).height(20)
      }
      .width(44)
      .height(44)
      .borderRadius($r('app.float.radius_pill'))
      .backgroundColor($r('app.color.bg_panel'))
      .onClick(() => {
        this.toast(AppI18n.text('hosts_filter_later'));
      })

      TextInput({ text: this.query, placeholder: AppI18n.text('hosts_search') })
        .layoutWeight(1)
        .height(44)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_muted'))
        .backgroundColor($r('app.color.bg_panel'))
        .borderRadius($r('app.float.radius_pill'))
        .padding({ left: 16, right: 16 })
        .onChange((value: string) => {
          this.query = value;
        })

      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.plus'))
          .fontSize(20)
          .fontColor([$r('app.color.bg_base')])
      }
      .width(44)
      .height(44)
      .borderRadius($r('app.float.radius_pill'))
      .backgroundColor($r('app.color.surface_bright'))
      .onClick(() => {
        this.toast(AppI18n.text('hosts_new_workspace_later'));
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
    .margin({ bottom: 24 })
  }

  build() {
    HdsNavDestination() {
      Column() {
        if (this.loading) {
          Column() {
            LoadingProgress().width(32).height(32).color($r('app.color.text_secondary'))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          Scroll() {
            Column() {
              this.banner()
              this.section(AppI18n.text('hosts_pinned'), 'pinned')
              this.section(AppI18n.text('hosts_in_progress'), 'progress')
              this.section(AppI18n.text('hosts_in_review'), 'review')
              if (this.filteredRows().length === 0) {
                this.emptyView()
              }
              Blank().height(80)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 72 })
          }
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.None)
        }
        this.bottomBar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .titleBar({
      content: {
        title: {
          mainTitle: this.hostName,
          subTitle: this.stateLabel()
        },
        menu: this.menuOptions()
      },
      style: {
        scrollEffectOpts: {
          enableScrollEffect: false,
          scrollEffectType: ScrollEffectType.GRADIENT_BLUR
        },
        systemMaterialEffect: {
          materialType: hdsMaterial.MaterialType.IMMERSIVE,
          materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
        }
      },
      avoidLayoutSafeArea: false,
      enableComponentSafeArea: false
    })
    .titleMode(HdsNavDestinationTitleMode.MINI)
    .backgroundColor($r('app.color.bg_base'))
  }
}
