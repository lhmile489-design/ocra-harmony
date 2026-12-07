import * as fs from 'node:fs';
import { appTasks, AppOhosConfig } from '@ohos/hvigor-ohos-plugin';

interface ExternalSigningMap {
  [profile: string]: NonNullable<NonNullable<AppOhosConfig['overrides']>['signingConfig']>;
}

/**
 * 按环境变量从仓库外 JSON 动态注入签名配置，避免 build-profile.json5 写入密码或本机路径。
 * 用法：设置 ORCA_SIGNING_CONFIG=<外部json路径> 与 ORCA_SIGNING_PROFILE=debug|release；
 * 未设置时不注入任何覆盖项（保持默认未签名构建，兼容 CI 与 DevEco 手动配置）。
 */
function loadExternalOhosConfig(): AppOhosConfig | undefined {
  const configPath = process.env.ORCA_SIGNING_CONFIG;
  const profileName = process.env.ORCA_SIGNING_PROFILE;
  if (!configPath || !profileName) {
    return undefined;
  }
  if (!fs.existsSync(configPath)) {
    throw new Error(`ORCA_SIGNING_CONFIG file not found: ${configPath}`);
  }
  const parsed = JSON.parse(fs.readFileSync(configPath, 'utf8')) as ExternalSigningMap;
  const selected = parsed[profileName];
  if (!selected) {
    throw new Error(`Signing profile "${profileName}" not found in ${configPath}`);
  }
  return {
    overrides: {
      signingConfig: {
        type: selected.type,
        material: selected.material
      }
    }
  };
}

const ohosConfig = loadExternalOhosConfig();

export default ohosConfig
  ? {
      system: appTasks, /* Built-in plugin of Hvigor. It cannot be modified. */
      plugins: [],
      config: {
        ohos: ohosConfig
      }
    }
  : {
      system: appTasks, /* Built-in plugin of Hvigor. It cannot be modified. */
      plugins: []       /* Custom plugin to extend the functionality of Hvigor. */
    };
