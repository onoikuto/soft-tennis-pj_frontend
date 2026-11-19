import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:soft_tennis_scoring/screens/privacy_policy_screen.dart';
import 'package:soft_tennis_scoring/services/subscription_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'dart:async';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _isSubscribed = false;
  bool _isLoading = true;
  final SubscriptionService _subscriptionService = SubscriptionService();
  StreamSubscription<List<PurchaseDetails>>? _purchaseStreamSubscription;

  /// App Store Connect側で設定された実際のサブスクリプション商品情報
  /// （価格・期間はここから取得し、ハードコードしない）
  ProductDetails? _product;

  @override
  void initState() {
    super.initState();
    _initializeSubscription();
  }

  Future<void> _initializeSubscription() async {
    // 購入更新のリスナーを設定
    _subscriptionService.listenToPurchaseUpdates((purchaseDetails) {
      _handlePurchaseUpdate(purchaseDetails);
    });

    // 実際の商品情報（価格など）を取得
    final product = await _subscriptionService.getSubscriptionProduct();
    if (mounted) {
      setState(() => _product = product);
    }

    // サブスクリプション状態を読み込む
    await _loadSubscriptionStatus();
  }

  Future<void> _loadSubscriptionStatus() async {
    setState(() {
      _isLoading = true;
    });
    
    final bool subscribed = await SubscriptionService.isSubscribed();
    setState(() {
      _isSubscribed = subscribed;
      _isLoading = false;
    });
  }

  void _handlePurchaseUpdate(PurchaseDetails purchaseDetails) {
    if (purchaseDetails.status == PurchaseStatus.purchased ||
        purchaseDetails.status == PurchaseStatus.restored) {
      // 購入が完了した場合
      _loadSubscriptionStatus();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('プレミアムプランに登録しました'),
            backgroundColor: Color(0xFF4CAF50),
          ),
        );
      }
    } else if (purchaseDetails.status == PurchaseStatus.error) {
      // エラーが発生した場合
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('購入に失敗しました: ${purchaseDetails.error?.message ?? "不明なエラー"}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else if (purchaseDetails.status == PurchaseStatus.pending) {
      // 購入処理中（支払いシートが表示されている）
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }
    }
  }

  /// 購入失敗理由をユーザー向けの文言に変換
  ///
  /// 開発者向けの技術的な詳細（Product IDやApp Store Connectの設定に関する内容）は
  /// SubscriptionService側でログにのみ出力しており、ここでは一般的な案内のみを表示する。
  String _purchaseFailureMessage() {
    switch (SubscriptionService.lastFailureReason) {
      case PurchaseFailureReason.storeUnavailable:
        return 'App Storeに接続できませんでした。ネットワーク環境をご確認のうえ、再度お試しください。';
      case PurchaseFailureReason.productNotFound:
        return '現在プレミアムプランを購入できません。しばらくしてから再度お試しいただくか、アプリを最新版に更新してください。';
      case PurchaseFailureReason.purchaseFlowFailed:
      case PurchaseFailureReason.none:
        return '購入処理を開始できませんでした。しばらくしてから再度お試しください。';
    }
  }

  Future<void> _purchaseSubscription() async {
    if (_isSubscribed) {
      // 既に購入済みの場合は解約処理（実際の解約はApp Storeの設定から）
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('解約はApp Storeの設定から行ってください'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final bool success = await _subscriptionService.purchaseSubscription();
      if (success && mounted) {
        // 購入フロー開始済み → 支払いシートが表示される想定
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('購入画面を表示しています。支払いシートが下に出ない場合は、設定＞デベロッパ＞サンドボックスアカウントでログインしてください。'),
            backgroundColor: Color(0xFF6B4EE6),
            duration: Duration(seconds: 4),
          ),
        );
      } else if (!success && mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_purchaseFailureMessage()),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: '再試行',
              textColor: Colors.white,
              onPressed: _purchaseSubscription,
            ),
          ),
        );
      }
      // 成功した場合は支払いシートが表示され、購入完了は_handlePurchaseUpdateで処理される
      // ローディング状態は_handlePurchaseUpdateで管理される
    } catch (e) {
      // 開発者向けの詳細はログにのみ出力し、ユーザーには一般的な文言を表示する
      debugPrint('購入処理で予期しないエラー: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('購入処理でエラーが発生しました。しばらくしてから再度お試しください。'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: '再試行',
              textColor: Colors.white,
              onPressed: _purchaseSubscription,
            ),
          ),
        );
      }
    }
  }

  Future<void> _restorePurchases() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await _subscriptionService.restorePurchases();
      await _loadSubscriptionStatus();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('購入情報を復元しました'),
            backgroundColor: Color(0xFF4CAF50),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('復元に失敗しました: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _purchaseStreamSubscription?.cancel();
    _subscriptionService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFCFCFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'サブスクリプション',
          style: TextStyle(
            color: Color(0xFF333333),
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 現在のステータス
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _isSubscribed
                              ? const Color(0xFF4CAF50)
                              : const Color(0xFFE0E0E0),
                          width: _isSubscribed ? 2 : 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: _isSubscribed
                                  ? const Color(0xFFE8F5E9)
                                  : const Color(0xFFF5F5F5),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isSubscribed ? Icons.workspace_premium : Icons.star_border,
                              size: 32,
                              color: _isSubscribed
                                  ? const Color(0xFF4CAF50)
                                  : const Color(0xFF888888),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _isSubscribed ? 'プレミアムプラン' : 'フリープラン',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: _isSubscribed
                                  ? const Color(0xFF4CAF50)
                                  : const Color(0xFF333333),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _isSubscribed
                                ? 'すべての機能をご利用いただけます'
                                : '一部機能が制限されています',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // プレミアム機能一覧
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'プレミアム機能',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildFeatureItem(
                            Icons.block,
                            '広告非表示',
                            '煩わしい広告を完全に非表示にします',
                            _isSubscribed,
                          ),
                          const SizedBox(height: 8),
                          // 分析+機能
                          _buildFeatureItemWithDetails(
                            Icons.insights,
                            '分析+',
                            '試合中にポイント詳細を記録できます',
                            [
                              '1stサーブ成功/フォルトの記録',
                              'ウィナー/エラーの記録（選手別）',
                              '記録データから詳細統計を自動計算',
                            ],
                            _isSubscribed,
                          ),
                          const SizedBox(height: 8),
                          // 詳細統計
                          _buildFeatureItemWithDetails(
                            Icons.analytics,
                            '詳細統計',
                            '高度な統計データで試合を分析',
                            [
                              '1stサーブ成功率・得点率',
                              'ウィナー / エラー（選手別）',
                              'ファイナルゲーム勝率',
                              'デュース勝率',
                              'ゲーム別得点状況',
                            ],
                            _isSubscribed,
                          ),
                          const SizedBox(height: 8),
                          _buildFeatureItem(
                            Icons.groups,
                            'クラブ別統計',
                            '所属クラブごとの統計データを確認',
                            _isSubscribed,
                          ),
                          _buildFeatureItem(
                            Icons.person,
                            '選手別統計',
                            '選手個人の詳細な統計データを確認',
                            _isSubscribed,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // 価格情報
                    if (!_isSubscribed)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF6B4EE6), Color(0xFF9B6DFF)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'プレミアムプラン',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_product != null)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    _product!.price,
                                    style: const TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      ' / 月',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              const Text(
                                '価格を読み込めませんでした',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.white70,
                                ),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    // アクションボタン
                    ElevatedButton(
                      onPressed: _isLoading ? null : _purchaseSubscription,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isSubscribed
                            ? Colors.grey[200]
                            : const Color(0xFF6B4EE6),
                        foregroundColor: _isSubscribed
                            ? Colors.grey[700]
                            : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              _isSubscribed ? 'プランを解約する' : 'プレミアムに登録する',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                    if (!_isSubscribed) ...[
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _isLoading ? null : _restorePurchases,
                        child: Text(
                          '購入を復元する',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    // 注意事項
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '注意事項',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '• サブスクリプションは自動更新されます\n'
                            '• 解約は次の更新日の24時間前までに行ってください\n'
                            '• 購入後のキャンセル・返金はできません',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 利用規約・プライバシーポリシーへのリンク
                    // （Appleガイドライン3.1.2: 自動更新サブスクリプションは購入前に
                    //  利用規約とプライバシーポリシーの両方へのリンクを明示する必要がある）
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton(
                          onPressed: () async {
                            final url = Uri.parse('https://onoikuto.github.io/soft-tennis-pj_frontend/terms_of_service.html');
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url, mode: LaunchMode.externalApplication);
                            } else {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('利用規約ページを開けませんでした'),
                                  ),
                                );
                              }
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '利用規約',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.open_in_new,
                                size: 14,
                                color: Colors.grey[600],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '  ・  ',
                          style: TextStyle(fontSize: 12, color: Colors.grey[400]),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PrivacyPolicyScreen(),
                              ),
                            );
                          },
                          child: Text(
                            'プライバシーポリシー',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[600],
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFeatureItem(
    IconData icon,
    String title,
    String description,
    bool isEnabled,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isEnabled
                  ? const Color(0xFFE8F5E9)
                  : const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isEnabled
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFF888888),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                    if (isEnabled) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.check_circle,
                        size: 14,
                        color: Color(0xFF4CAF50),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItemWithDetails(
    IconData icon,
    String title,
    String description,
    List<String> details,
    bool isEnabled,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isEnabled ? const Color(0xFFF0FDF4) : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isEnabled ? const Color(0xFF86EFAC) : const Color(0xFFE5E5E5),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isEnabled
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: isEnabled
                      ? const Color(0xFF22C55E)
                      : const Color(0xFF888888),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF333333),
                          ),
                        ),
                        if (isEnabled) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.check_circle,
                            size: 14,
                            color: Color(0xFF4CAF50),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...details.map((detail) => Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.check,
                  size: 14,
                  color: isEnabled 
                      ? const Color(0xFF22C55E)
                      : Colors.grey[400],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    detail,
                    style: TextStyle(
                      fontSize: 12,
                      color: isEnabled
                          ? const Color(0xFF374151)
                          : Colors.grey[500],
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }
}
