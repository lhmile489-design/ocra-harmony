import { describe, it, expect } from '@ohos/hypium';
import {
  MobileRelayEndpoint,
  PairingRelay
} from '../main/ets/core/relay/relay-contract';
import {
  RELAY_DIRECTOR_RESPONSE_MAX_BYTES,
  RelayDirectorHttpError,
  RelayDirectorMoveNotNewerError,
  RelayDirectorResolveTimeoutError,
  RelayHttpClient,
  RelayHttpResponse,
  RelayResolveTimeoutBudget,
  parseRetryAfterHeaderMs,
  resolveInviteThroughDirector,
  resolveResumeEndpoint
} from '../main/ets/core/relay/relay-director';
import { RelaySocket, RelaySocketEvents } from '../main/ets/core/relay/relay-socket';

// M4-02B：Director WS move 与 HTTPS resolve（假 socket/HTTP，无系统 Kit）。

const RELAY_HOST_ID: string = 'Yw3NKWbEM2aRElRI';
const INVITE: string = 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

class DirectorFakeSocket implements RelaySocket {
  events: RelaySocketEvents | null = null;
  sent: string[] = [];
  closed: boolean = false;

  connect(url: string, events: RelaySocketEvents): void {
    this.events = events;
    events.opened();
  }

  sendText(value: string): boolean {
    this.sent.push(value);
    return true;
  }

  sendBinary(value: ArrayBuffer): boolean {
    return true;
  }

  close(): void {
    this.closed = true;
  }

  receive(value: string): void {
    if (this.events !== null) {
      this.events.text(value);
    }
  }
}

class FakeHttp implements RelayHttpClient {
  response: RelayHttpResponse = new RelayHttpResponse();
  error: Error | null = null;
  lastUrl: string = '';
  lastBody: string = '';
  lastTimeout: number = 0;

  async postJson(url: string, bodyText: string, timeoutMs: number): Promise<RelayHttpResponse> {
    this.lastUrl = url;
    this.lastBody = bodyText;
    this.lastTimeout = timeoutMs;
    if (this.error !== null) {
      throw this.error;
    }
    return this.response;
  }
}

function inviteRelay(): PairingRelay {
  const relay = new PairingRelay();
  relay.directorUrl = 'https://relay.onorca.dev';
  relay.cellUrl = 'https://relay-c1.onorca.dev';
  relay.assignmentEpoch = 7;
  relay.relayHostId = RELAY_HOST_ID;
  relay.inviteToken = INVITE;
  relay.inviteExpiresAt = 1_800_000_300_000;
  return relay;
}

function resumeEndpoint(): MobileRelayEndpoint {
  const endpoint = new MobileRelayEndpoint();
  endpoint.directorUrl = 'https://relay.onorca.dev';
  endpoint.cellUrl = 'https://relay-c1.onorca.dev';
  endpoint.assignmentEpoch = 7;
  endpoint.relayHostId = RELAY_HOST_ID;
  return endpoint;
}

function okResponse(cellUrl: string, epoch: number): RelayHttpResponse {
  const response = new RelayHttpResponse();
  response.status = 200;
  response.headers['content-type'] = 'application/json';
  response.bodyText = JSON.stringify({
    v: 1,
    cellUrl,
    assignmentEpoch: epoch,
    leaseExpiresAt: 1_800_000_300_000
  });
  return response;
}

export default function relayDirectorTest() {
  describe('relayDirector', () => {
    it('invite-move-accepts-strictly-newer-epoch', 0, async () => {
      const socket = new DirectorFakeSocket();
      const promise = resolveInviteThroughDirector(inviteRelay(), (): RelaySocket => socket, 2_000);
      expect(socket.sent[0].indexOf('"type":"relay-auth"') > 0).assertTrue();
      socket.receive('{"type":"relay-moved","v":1,"cellUrl":"https://relay-c2.onorca.dev","assignmentEpoch":8}');
      const moved = await promise;
      expect(moved.cellUrl).assertEqual('https://relay-c2.onorca.dev');
      expect(moved.assignmentEpoch).assertEqual(8);
      expect(moved.inviteToken).assertEqual(INVITE);
      expect(socket.closed).assertTrue();
    });

    it('invite-move-rejects-non-newer-epoch', 0, async () => {
      const socket = new DirectorFakeSocket();
      const promise = resolveInviteThroughDirector(inviteRelay(), (): RelaySocket => socket, 2_000);
      socket.receive('{"type":"relay-moved","v":1,"cellUrl":"https://relay-c1.onorca.dev","assignmentEpoch":7}');
      let notNewer: boolean = false;
      try {
        await promise;
      } catch (error) {
        notNewer = error instanceof RelayDirectorMoveNotNewerError;
      }
      expect(notNewer).assertTrue();
    });

    it('resume-resolve-success-and-epoch-advance', 0, async () => {
      const http = new FakeHttp();
      http.response = okResponse('https://relay-c2.onorca.dev', 8);
      const budget = new RelayResolveTimeoutBudget();
      const result = await resolveResumeEndpoint(resumeEndpoint(), INVITE, http, budget);
      expect(result.endpoint.cellUrl).assertEqual('https://relay-c2.onorca.dev');
      expect(result.endpoint.assignmentEpoch).assertEqual(8);
      expect(result.leaseExpiresAt).assertEqual(1_800_000_300_000);
      expect(http.lastUrl).assertEqual('https://relay.onorca.dev/v1/resolve');
      expect(http.lastBody.indexOf('"relayHostId"') > 0).assertTrue();
      expect(http.lastBody.indexOf(INVITE) > 0).assertTrue();
      expect(http.lastTimeout).assertEqual(5_000);
    });

    it('resume-resolve-keeps-cell-on-equal-epoch', 0, async () => {
      const http = new FakeHttp();
      http.response = okResponse('https://relay-c9.onorca.dev', 7);
      const result = await resolveResumeEndpoint(
        resumeEndpoint(), INVITE, http, new RelayResolveTimeoutBudget());
      expect(result.endpoint.cellUrl).assertEqual('https://relay-c1.onorca.dev');
    });

    it('resume-resolve-rejects-lower-epoch-and-large-body', 0, async () => {
      const lower = new FakeHttp();
      lower.response = okResponse('https://relay-c2.onorca.dev', 6);
      let lowerRejected: boolean = false;
      try {
        await resolveResumeEndpoint(resumeEndpoint(), INVITE, lower, new RelayResolveTimeoutBudget());
      } catch (error) {
        lowerRejected = true;
      }
      expect(lowerRejected).assertTrue();

      const large = new FakeHttp();
      large.response = okResponse('https://relay-c2.onorca.dev', 8);
      large.response.bodyText = 'x'.repeat(RELAY_DIRECTOR_RESPONSE_MAX_BYTES + 1);
      let largeRejected: boolean = false;
      try {
        await resolveResumeEndpoint(resumeEndpoint(), INVITE, large, new RelayResolveTimeoutBudget());
      } catch (error) {
        largeRejected = true;
      }
      expect(largeRejected).assertTrue();
    });

    it('resume-http-401-carries-retry-after', 0, async () => {
      const http = new FakeHttp();
      http.response.status = 401;
      http.response.headers['retry-after'] = '7';
      let failure: RelayDirectorHttpError | null = null;
      try {
        await resolveResumeEndpoint(resumeEndpoint(), INVITE, http, new RelayResolveTimeoutBudget());
      } catch (error) {
        failure = error as RelayDirectorHttpError;
      }
      expect(failure === null ? -1 : failure.status).assertEqual(401);
      expect(failure === null ? -1 : (failure.retryAfterMs ?? -1)).assertEqual(7_000);
    });

    it('timeout-budget-widens-until-success', 0, async () => {
      const budget = new RelayResolveTimeoutBudget();
      const http = new FakeHttp();
      http.error = new RelayDirectorResolveTimeoutError(5_000) as Error;
      let timedOut: boolean = false;
      try {
        await resolveResumeEndpoint(resumeEndpoint(), INVITE, http, budget);
      } catch (error) {
        timedOut = error instanceof RelayDirectorResolveTimeoutError;
      }
      expect(timedOut).assertTrue();
      expect(budget.timeoutMs).assertEqual(10_000);

      http.error = null;
      http.response = okResponse('https://relay-c1.onorca.dev', 7);
      await resolveResumeEndpoint(resumeEndpoint(), INVITE, http, budget);
      expect(budget.timeoutMs).assertEqual(5_000);
    });

    it('retry-after-parser-seconds-date-and-invalid', 0, () => {
      const now: number = 1_800_000_000_000;
      expect(parseRetryAfterHeaderMs('7', 120_000, now)).assertEqual(7_000);
      expect(parseRetryAfterHeaderMs('999', 120_000, now)).assertEqual(120_000);
      expect(parseRetryAfterHeaderMs('0', 120_000, now) === null).assertTrue();
      expect(parseRetryAfterHeaderMs('not-a-date', 120_000, now) === null).assertTrue();
      const future: string = new Date(now + 5_000).toUTCString();
      expect(parseRetryAfterHeaderMs(future, 120_000, now)).assertEqual(5_000);
    });
  });
}
