/**
 * M0-06 Mock Server 固定测试参数（非生产值）。
 * 服务端私钥文件在仓库外：harmony/spikes/risk-probe/evidence/mock-server-key.json。
 * 启动 Mock 时须指定：
 *   MOCK_SERVER_KEY_FILE=<orca>/harmony/spikes/risk-probe/evidence/mock-server-key.json
 * 公钥是 pins 的测试主机公钥，非秘密；令牌是 Mock 固定测试令牌。
 */
export const MOCK_SERVER_ENDPOINT: string = 'ws://10.0.2.2:6769';
export const MOCK_SERVER_PUBLIC_KEY_B64: string = 'GB2rTnbrFpDoST0n0+n9ncMtUMD8G6Mi3E1xXJSuxSM=';
export const MOCK_DEVICE_TOKEN: string = 'mock-device-token';
