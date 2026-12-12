import Foundation

/// 截图内容分类。纯函数、不依赖 UIKit 和相册，可以单测。
///
/// 两级判断：
///  1. 强特征词 —— 出现某个词就几乎必然是那一类（"验证码""段位""换乘"）
///  2. 计分 —— 没有强特征时，哪一类的普通词命中最多（至少 2 个）算哪一类
///  3. 兜底 —— 文字很长算长文，没文字算其他
///
/// 宁可归到"其他"，也不硬塞进一个类目：类目错会让用户按类目批量清理时出错。
enum CategoryEngine {

    struct Input {
        var text: String = ""
        /// 宽 / 高
        var aspectRatio: Double = 0.46
        /// 长文判定的字数门槛
        var longTextThreshold: Int = 80

        init(text: String, aspectRatio: Double = 0.46, longTextThreshold: Int = 80) {
            self.text = text
            self.aspectRatio = aspectRatio
            self.longTextThreshold = longTextThreshold
        }
    }

    /// 顺序即优先级。前三条是用户最关心的类目，也最容易误判，所以放最前面。
    static let hardRules: [(ShotCategory, [String])] = [
        (.code, ["验证码", "校验码", "取件码", "取货码", "提货码", "动态码",
                 "临时密码", "一次性密码", "口令"]),
        (.qrCode, ["二维码", "扫一扫", "条形码", "扫我", "请扫码", "扫码添加",
                   "扫一扫添加", "出示付款码", "收款码", "付款码", "加好友"]),
        (.receipt, ["订单号", "支付成功", "付款成功", "交易成功", "扣款成功",
                    "实付", "合计", "小票", "发票", "账单", "退款", "到账",
                    "收款方", "余额宝"]),
        (.game, ["段位", "战力", "抽卡", "MVP", "连击", "副本", "排位",
                 "体力值", "上分", "吃鸡", "原神", "王者荣耀", "十连", "保底",
                 "结算奖励", "胜场", "战绩",
                 // 真实截图补出来的：王者荣耀的局内 HUD、巅峰赛结算、
                 // 和平精英的排名条。这些词几乎只出现在游戏里。
                 "击杀", "助攻", "淘汰", "回城", "闪现", "信号区",
                 "巅峰赛", "排位赛", "对局", "和平精英", "输出伤害",
                 "经济占比", "出装", "英雄池"]),
        (.chat, ["对方正在输入", "撤回了一条消息", "群聊", "拍了拍",
                 "发送给", "语音通话", "通话时长"]),
        (.map, ["换乘", "号线", "导航", "打车", "行程", "登机口", "车次",
                "预计到达", "步行导航", "公交站"]),
        (.video, ["倍速", "弹幕", "正片", "预告片", "追剧", "播放列表",
                  "缓存完成", "会员抢先看", "已缓存", "全集"]),
        (.shopping, ["已发货", "待收货", "确认收货", "运单号", "已签收",
                     "购物车", "快递", "物流", "商品详情", "加入购物车"]),
        (.document, ["表格", "页码", "文档", "PDF", "Word", "Excel"]),
        (.social, ["小红书", "微博", "抖音", "朋友圈", "私信", "话题",
                   "热门", "转发微博"]),
        (.system, ["关于本机", "存储空间", "蜂窝网络", "电池健康",
                   "隐私与安全", "通用", "设置", "Wi-Fi", "蓝牙"]),
        (.article, ["阅读原文", "发布于", "公众号", "字数", "摘要",
                    "责任编辑", "作者"])
    ]

    /// 没有强特征时的计分表。用词比强特征更泛，所以要求至少命中 2 个。
    static let softRules: [(ShotCategory, [String])] = [
        (.receipt, ["¥", "￥", "元", "支付", "付款", "收款", "金额", "优惠",
                    "折扣", "原价", "余额", "交易",
                    // 挂号/缴费类凭证没有"订单号"，只有这些词
                    "预约", "挂号", "就诊", "缴费"]),
        (.shopping, ["订单", "商家", "包裹", "地址", "规格", "库存", "店铺",
                     "价格", "购买", "下单"]),
        (.game, ["等级", "经验", "奖励", "挑战", "排行", "角色", "皮肤",
                 "金币", "钻石", "积分", "关卡", "英雄", "技能", "装备",
                 "队友", "输出", "伤害", "经济", "复活", "血量"]),
        (.chat, ["微信", "聊天", "消息", "回复", "好友", "消息记录",
                 "晚上", "明天", "在吗", "几点", "打电话", "等你", "见面",
                 "到家", "路上", "吃饭", "哈哈"]),
        (.video, ["视频", "播放", "剧集", "字幕", "高清", "1080P", "4K",
                  "投屏", "进度"]),
        (.map, ["地图", "公里", "米", "分钟", "路口", "出口", "公交",
                "地铁", "路线"]),
        (.document, ["文件", "签字", "条款", "甲方", "乙方", "金额",
                     "日期", "编号", "合同", "签署", "附件"]),
        (.social, ["点赞", "粉丝", "关注", "评论", "转发", "帖子",
                   "动态", "主页", "分享", "收藏", "热门", "话题"]),
        (.article, ["文章", "正文", "标题", "段落", "网页", "链接",
                    "分享至", "长按"]),
        (.system, ["开关", "选项", "允许", "通知", "权限", "版本", "更新"])
    ]

    /// 横屏截图（宽高比 ≥1.6）专用的游戏词。比 softRules 里的更泛，
    /// 但只在横屏这一种形状下生效，竖屏文章不会误命中。
    static let landscapeGameWords: [String] = [
        "英雄", "技能", "装备", "队友", "输出", "伤害", "经济", "击杀", "助攻",
        "复活", "血量", "金币", "段位", "战绩", "FPS", "淘汰", "信号区", "排位",
        "对局", "剩余", "存活", "巅峰"
    ]

    static func classify(_ input: Input) -> ShotCategory {
        let text = input.text
        // OCR 有时会把 PDF / 1080P 识别成小写，关键词匹配统一忽略大小写
        let lower = text.lowercased()

        func hits(_ word: String) -> Bool { lower.contains(word.lowercased()) }

        // 没有文字：只能靠形状猜，猜不准就给"其他"
        guard text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 else {
            return .other
        }

        // 0. 拼接长图（宽高比 < 0.34）且文字量很大，几乎一定是文章/网页。
        //    这一条要排在强特征之前：一篇文章里很可能顺口提到"取件码""二维码"，
        //    早先的版本因此把一篇讲截图管理的长文判成了"验证码 / 取件码"。
        if input.aspectRatio < 0.34, text.count >= 100 {
            return .article
        }

        // 1. 强特征：命中即定类
        for (category, words) in hardRules {
            if words.contains(where: hits) {
                return category
            }
        }

        // 2. 长图 + 有相当文字量，基本就是文章/网页。
        //    这一步要放在计分之前：长文里出现"收藏""分享"这种泛词太正常了，
        //    早先的版本因此把一篇文章判成了"社交 / 帖子"。
        if input.aspectRatio < 0.38, text.count >= 40 {
            return .article
        }

        // 3. 横屏截图基本只有三种来源：游戏、视频、横屏网页。
        //    视频有强特征（弹幕 / 第几集 / 已缓存）在前面就判掉了，
        //    剩下的横屏只要有 2 个游戏词就给游戏——横屏文章不会出现"队友""闪现""信号区"。
        if input.aspectRatio >= 1.6 {
            var gameScore = 0
            for word in landscapeGameWords where hits(word) { gameScore += 1 }
            if gameScore >= 2 { return .game }
        }

        // 4. 计分：至少 2 个普通词命中
        var best: (category: ShotCategory, score: Int)?
        for (category, words) in softRules {
            var score = 0
            for word in words where hits(word) { score += 1 }
            if score >= 2, score > (best?.score ?? 0) {
                best = (category, score)
            }
        }
        if let best { return best.category }

        // 4. 兜底：很长的一屏文字当文章——但只限竖屏/长图。
        //    横屏截图（比例 ≥1.6）没有"长文"这回事，文字多通常是游戏结算面板，
        //    早先的版本把两张王者结算图判成了"文章 / 网页"。
        if input.aspectRatio >= 1.6 {
            return .other
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count >= input.longTextThreshold {
            return .article
        }
        return .other
    }
}
