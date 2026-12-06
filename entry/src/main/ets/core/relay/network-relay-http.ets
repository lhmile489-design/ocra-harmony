/**
 * RelayHttpClient 的 HarmonyOS http 实现（M4-02B）。
 * SDK：@ohos.net.http（createHttp @since 6；HttpRequestOptions.connectTimeout/readTimeout @since 6/9）。
 * 超时用 JS 计时器兜底（SDK 超时错误码 2300028），响应体按 STRING 读取，大小上限由 director 层校验。
 */
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import {
  RelayDirectorResolveTimeoutError,
  RelayHttpClient,
  RelayHttpResponse
} from './relay-director';

const HTTP_TIMEOUT_CODE: number = 2300028;

export class NetworkRelayHttp implements RelayHttpClient {
  async postJson(url: string, bodyText: string, timeoutMs: number): Promise<RelayHttpResponse> {
    const request = http.createHttp();
    let timer: number = 0;
    try {
      const headers: Record<string, string> = {};
      headers['content-type'] = 'application/json';
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: headers,
        extraData: bodyText,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: timeoutMs,
        readTimeout: timeoutMs
      };
      const timeout = new Promise<http.HttpResponse>((resolve: (value: http.HttpResponse) => void,
        reject: (reason?: Error) => void): void => {
        timer = setTimeout((): void => {
          reject(new RelayDirectorResolveTimeoutError(timeoutMs) as Error);
        }, timeoutMs);
      });
      const response: http.HttpResponse = await Promise.race([request.request(url, options), timeout]);
      const result = new RelayHttpResponse();
      result.status = response.responseCode;
      result.bodyText = typeof response.result === 'string' ? response.result as string : '';
      const rawHeaders = response.header as Record<string, Object>;
      const keys: string[] = Object.keys(rawHeaders);
      for (let i = 0; i < keys.length; i++) {
        const value: Object = rawHeaders[keys[i]];
        if (typeof value === 'string') {
          result.headers[keys[i]] = value as string;
        }
      }
      return result;
    } catch (error) {
      if (error instanceof RelayDirectorResolveTimeoutError) {
        throw error;
      }
      const err: BusinessError = error as BusinessError;
      if (err !== undefined && err !== null && err.code === HTTP_TIMEOUT_CODE) {
        throw new RelayDirectorResolveTimeoutError(timeoutMs);
      }
      throw new Error(`relay http failed: ${err === undefined || err === null ? 'unknown' : err.code}`);
    } finally {
      if (timer !== 0) {
        clearTimeout(timer);
      }
      request.destroy();
    }
  }
}
