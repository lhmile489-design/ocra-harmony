/**
 * B1-08 智能体 Tab（M1-06）。
 * 真实 worktree.ps agent 行按状态分组；底部悬浮搜索栏；筛选按电脑。
 * 清除/标记已读等写操作留后续；本任务只读。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { promptAction } from '@kit.ArkUI';
import { StoredHostProfile } from '../../core/store/HostProfile';
import {
  WorktreeAgentItem,
  agentDetail,
  agentIsDone,
  agentIsWorking,
  agentNeedsYou,
  agentTitle,
  formatRelativeTime
} from '../worktrees/WorktreeModels';
import { HostWorkspacesParam } from '../hosts/HostWorkspacesPage';

@ComponentV2
export struct AgentsTabContent {
  @Param agents: WorktreeAgentItem[] = [];
  @Param hosts: StoredHostProfile[] = [];
  @Param loading: boolean = false;
  @Param error: boolean = false;
  @Param bottomInset: number = 84;
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local query: string = '';
  @Local hostFilter: string = '';
  private now: number = Date.now();

  private hostName(hostId: string): string {
    for (let i = 0; i < this.hosts.length; i++) {
      if (this.hosts[i].id === hostId) {
        return this.hosts[i].name;
      }
    }
    return '';
  }

  private matches(item: WorktreeAgentItem): boolean {
    if (this.hostFilter.length > 0 && item.hostId !== this.hostFilter) {
      return false;
    }
    const query: string = this.query.trim().toLowerCase();
    if (query.length === 0) {
      return true;
    }
    const haystack: string = `${agentTitle(item.agent)} ${agentDetail(item.agent)} ` +
      `${item.workspaceName} ${item.repo} ${item.agent.agentType}`.toLowerCase();
    return haystack.indexOf(query) >= 0;
  }

  private group(kind: string): WorktreeAgentItem[] {
    const result: WorktreeAgentItem[] = [];
    for (let i = 0; i < this.agents.length; i++) {
      const item: WorktreeAgentItem = this.agents[i];
      if (!this.matches(item)) {
        continue;
      }
      if (kind === 'needs' && agentNeedsYou(item.agent)) {
        result.push(item);
      } else if (kind === 'working' && agentIsWorking(item.agent)) {
        result.push(item);
      } else if (kind === 'done' && agentIsDone(item.agent)) {
        result.push(item);
      }
    }
    result.sort((a: WorktreeAgentItem, b: WorktreeAgentItem): number => {
      const at: number = b.agent.updatedAt ?? b.agent.stateStartedAt ?? 0;
      const bt: number = a.agent.updatedAt ?? a.agent.stateStartedAt ?? 0;
      return at - bt;
    });
    return result;
  }

  @Builder
  filterItem(label: string, hostId: string) {
    Row() {
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor(this.hostFilter === hostId
          ? $r('app.color.accent_blue')
          : $r('app.color.text_primary'))
      Blank()
    }
    .width('100%')
    .height(44)
    .padding({ left: 12, right: 12 })
    .onClick(() => {
      this.hostFilter = hostId;
    })
  }

  @Builder
  filterMenu() {
    Column() {
      this.filterItem(AppI18n.text('agents_all_computers'), '')
      ForEach(this.hosts, (host: StoredHostProfile) => {
        this.filterItem(host.name, host.id)
      }, (host: StoredHostProfile) => host.id)
    }
    .width(180)
    .padding(8)
    .backgroundColor($r('app.color.sheet_surface'))
    .borderRadius($r('app.float.radius_surface'))
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 2000 });
    } catch (error) {
      // Toast 失败不影响页面。
    }
  }

  @Builder
  agentRow(item: WorktreeAgentItem) {
    Row({ space: 12 }) {
      if (agentNeedsYou(item.agent)) {
        Image($r('app.media.ic_agent_need_you'))
          .width(20)
          .height(20)
          .objectFit(ImageFit.Contain)
      } else if (agentIsWorking(item.agent)) {
        Image($r('app.media.ic_agent_working'))
          .width(20)
          .height(20)
          .objectFit(ImageFit.Contain)
      } else {
        Column()
          .width(8)
          .height(8)
          .borderRadius($r('app.float.radius_pill'))
          .backgroundColor($r('app.color.status_green'))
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
            Text(AppI18n.text('agents_needs_you'))
              .fontSize($r('app.float.text_meta_size'))
              .fontColor($r('app.color.agent_question_text'))
              .backgroundColor($r('app.color.agent_question_tint'))
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .borderRadius($r('app.float.radius_pill'))
              .margin({ left: 8 })
          }
          Text(formatRelativeTime(item.agent.updatedAt ?? item.agent.stateStartedAt, this.now))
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
  section(title: string, kind: string, count: number) {
    if (count > 0) {
      Column() {
        Row() {
          Text(title)
            .fontSize($r('app.float.text_headline_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
          Text(`${count}`)
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_secondary'))
            .margin({ left: 6 })
          Blank()
          if (kind === 'done') {
            Text(AppI18n.text('agents_clear'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.accent_blue'))
              .onClick(() => {
                this.toast(AppI18n.text('agents_clear_later'));
              })
          }
        }
        .width('100%')
        .height(44)

        Column() {
          ForEach(this.group(kind), (item: WorktreeAgentItem, index: number) => {
            this.agentRow(item)
            if (index < this.group(kind).length - 1) {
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
      .width('100%')
      .margin({ bottom: 8 })
    }
  }

  @Builder
  emptyView() {
    Column({ space: 8 }) {
      Text(this.query.trim().length > 0 ? AppI18n.text('agents_no_matching') : AppI18n.text('agents_no_running'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
      Text(this.query.trim().length > 0
        ? AppI18n.text('agents_change_keyword')
        : AppI18n.text('agents_launch_hint'))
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
      .bindMenu(this.filterMenu)
      .onClick(() => {
        // bindMenu 由系统弹出。
      })

      TextInput({ text: this.query, placeholder: AppI18n.text('agents_search') })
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
        this.toast(AppI18n.text('agents_new_workspace_later'));
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
    .margin({ bottom: this.bottomInset })
  }

  build() {
    Column() {
      if (this.loading) {
        Column() {
          LoadingProgress().width(32).height(32).color($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.error) {
        Column({ space: 8 }) {
          Text(AppI18n.text('agents_computer_offline'))
            .fontSize($r('app.float.text_title_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
          Text(AppI18n.text('agents_status_hint'))
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.group('needs').length === 0 && this.group('working').length === 0 &&
        this.group('done').length === 0) {
        this.emptyView()
      } else {
        Scroll() {
          Column() {
            this.section(AppI18n.text('agents_needs_you'), 'needs', this.group('needs').length)
            this.section(AppI18n.text('agents_working'), 'working', this.group('working').length)
            this.section(AppI18n.text('agents_done'), 'done', this.group('done').length)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 8 })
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
  }
}
