import React, { useCallback, useEffect, useMemo, useRef } from 'react';
import { BackHandler, Linking, Modal, Pressable, SafeAreaView, StyleSheet, Text, View } from 'react-native';
import { WebView } from 'react-native-webview';
import type { ShouldStartLoadRequest, WebViewMessageEvent } from 'react-native-webview/lib/WebViewTypes';
import { DEFAULT_HOST, SignLink, SignSession, VERSION, type SignRequest, type SignResult } from './core';

export { DEFAULT_HOST, VERSION };
export type { SignRequest, SignResult, SignStatus } from './core';

/** True when `signUrl` is a LOOKA Sign link that the SDK will open. */
export function isSignLink(signUrl: string, host: string = DEFAULT_HOST): boolean {
  return new SignLink(host).prepare(signUrl) !== null;
}

export interface LookaSignViewProps {
  request: SignRequest;
  /** Called once. A hint for your UI: confirm `signed` on your server. */
  onResult: (result: SignResult) => void;
  /** Accessibility label of the close button (default "Close"). */
  closeLabel?: string;
  /** Set by `LookaSignModal` to close from the Android back button. */
  closeRef?: React.MutableRefObject<(() => void) | null>;
}

/** The signing page as a full-size view, with a close button. Put it in a screen or use `LookaSignModal`. */
export function LookaSignView({ request, onResult, closeLabel = 'Close', closeRef }: LookaSignViewProps) {
  const link = useMemo(() => new SignLink(request.host), [request.host]);
  const session = useMemo(() => new SignSession(request.finishOnSigned), [request.finishOnSigned]);
  const url = useMemo(() => link.prepare(request.signUrl), [link, request.signUrl]);
  const done = useRef(false);
  const finish = useCallback((result: SignResult) => {
    if (done.current) return;
    done.current = true;
    onResult(result);
  }, [onResult]);

  useEffect(() => {
    if (!url) finish({ status: 'error', reason: 'invalid_url' });
  }, [url, finish]);

  useEffect(() => {
    const close = () => finish(session.result());
    if (closeRef) closeRef.current = close;
    // Outside a Modal, the Android back button closes too.
    const sub = BackHandler.addEventListener('hardwareBackPress', () => {
      close();
      return true;
    });
    return () => {
      sub.remove();
      if (closeRef) closeRef.current = null;
    };
  }, [finish, session, closeRef]);

  const onMessage = useCallback((event: WebViewMessageEvent) => {
    const { data, url: from } = event.nativeEvent;
    // Only the main frame of the LOOKA Sign page may talk to the app.
    const top = (event.nativeEvent as { isTopFrame?: boolean }).isTopFrame;
    if (top === false || !link.isSignUrl(from)) return;
    const result = session.onMessage(data);
    if (result) finish(result);
  }, [link, session, finish]);

  const onShouldStart = useCallback((req: ShouldStartLoadRequest) => {
    if (req.isTopFrame === false) return true;
    switch (link.navigation(req.url)) {
      case 'load':
        return true;
      case 'external':
        Linking.openURL(req.url).catch(() => undefined);
        return false;
      default:
        return false;
    }
  }, [link]);

  if (!url) return null;
  return (
    <SafeAreaView style={styles.root}>
      <View style={styles.bar}>
        <Pressable accessibilityRole="button" accessibilityLabel={closeLabel} hitSlop={12}
          onPress={() => finish(session.result())} style={styles.close}>
          <Text style={styles.closeText}>✕</Text>
        </Pressable>
      </View>
      <WebView
        source={{ uri: url }}
        originWhitelist={[link.origin]}
        onShouldStartLoadWithRequest={onShouldStart}
        onMessage={onMessage}
        onError={() => finish(session.failure('network'))}
        onRenderProcessGone={() => finish(session.failure('webview_crashed'))}
        onContentProcessDidTerminate={() => finish(session.failure('webview_crashed'))}
        javaScriptEnabled
        domStorageEnabled
        incognito
        cacheEnabled={false}
        allowFileAccess={false}
        allowsBackForwardNavigationGestures={false}
        setSupportMultipleWindows={false}
        javaScriptCanOpenWindowsAutomatically={false}
        geolocationEnabled={false}
        mixedContentMode="never"
        style={styles.web}
      />
    </SafeAreaView>
  );
}

export interface LookaSignModalProps extends LookaSignViewProps {
  visible: boolean;
}

/** `LookaSignView` in a full-screen modal. Hide it in `onResult`. */
export function LookaSignModal({ visible, ...props }: LookaSignModalProps) {
  const closeRef = useRef<(() => void) | null>(null);
  return (
    <Modal visible={visible} animationType="slide" presentationStyle="fullScreen"
      onRequestClose={() => closeRef.current?.()}>
      {visible ? <LookaSignView {...props} closeRef={closeRef} /> : null}
    </Modal>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#fff' },
  bar: { height: 48, alignItems: 'flex-end', justifyContent: 'center', paddingHorizontal: 12 },
  close: { padding: 8 },
  closeText: { fontSize: 22, color: '#333' },
  web: { flex: 1 },
});
