/**
 * 配对错误 → 设计稿文案（M1-03）。不输出任何令牌、公钥或链接内容。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { PairingOfferError } from './PairingOffer';
import { PairingErrorCode, PairingFailure } from './PairingService';

export function offerErrorMessage(error: PairingOfferError | null): string {
  if (error === PairingOfferError.EMPTY || error === PairingOfferError.MISSING_CODE) {
    return AppI18n.text('pair_enter_code');
  }
  if (error === PairingOfferError.RUNTIME_SCOPE) {
    return AppI18n.text('pair_other_orca');
  }
  if (error === PairingOfferError.TOO_LONG) {
    return AppI18n.text('pair_code_too_long');
  }
  if (error === PairingOfferError.UNSUPPORTED_VERSION) {
    return AppI18n.text('pair_version_unsupported');
  }
  return AppI18n.text('pair_format_invalid');
}

export function pairingFailureBody(error: Error): string {
  if (error instanceof PairingFailure && error.code === PairingErrorCode.TIMEOUT) {
    return AppI18n.text('pair_timeout_25s');
  }
  return pairingFailureMessage(error);
}

export function pairingFailureMessage(error: Error): string {
  if (error instanceof PairingFailure) {
    if (error.code === PairingErrorCode.UNAUTHORIZED) {
      return AppI18n.text('pair_code_invalid');
    }
    if (error.code === PairingErrorCode.TIMEOUT) {
      return AppI18n.text('pair_connect_timeout');
    }
    if (error.code === PairingErrorCode.STORE_FAILED) {
      return AppI18n.text('pair_save_failed');
    }
    if (error.code === PairingErrorCode.INVALID_OFFER) {
      return AppI18n.text('pair_format_invalid');
    }
  }
  return AppI18n.text('pair_cannot_connect');
}
