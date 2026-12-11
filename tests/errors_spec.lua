local Errors = require("unified.errors")

-- 内部错误码翻译成中文。
eq(Errors.text("fanqie_unavailable"), "西红柿内容插件未安装或未启用")
eq(Errors.text("cache_not_supported"), "这个内容源暂不支持离线缓存")
eq(Errors.text("source_not_found"), "找不到这本书所属的内容源，请刷新书架")
eq(Errors.text("  invalid_book \n"), "书籍信息不完整，请刷新书架后重试")

-- 异步层的超时和轮询错误。
eq(Errors.text("async timeout"), "网络响应太慢，请稍后重试")
eq(Errors.text("async poll error: boom", "刷新失败"), "刷新失败")

-- Lua 报错和未知的英文代码不暴露给用户。
eq(Errors.text("...unified/main.lua:123: attempt to index a nil value"), "操作失败，请稍后重试")
eq(Errors.text("attempt to call a nil value", "无法获取目录"), "无法获取目录")
eq(Errors.text("some_new_code", "无法获取目录"), "无法获取目录")

-- 已经是中文的提示原样保留。
eq(Errors.text("登录尚未完成，请重新扫码"), "登录尚未完成，请重新扫码")
eq(Errors.text("请先连接 Wi-Fi"), "请先连接 Wi-Fi")

-- 空值与非字符串使用兜底文字。
eq(Errors.text(nil), "操作失败，请稍后重试")
eq(Errors.text(""), "操作失败，请稍后重试")
eq(Errors.text({}, "暂时无法加载"), "暂时无法加载")
eq(Errors.text(false, "暂时无法加载"), "暂时无法加载")
