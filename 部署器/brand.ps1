# 这个版本的名字和更新来源。定制版只换这个文件和图片。
# 定制版还可以写 Partner = @{ dark = '深色用的合作标志'; light = '浅色用的' } 和 Note = '某某定制版'，会显示在左上角
$Brand = @{
    # Name 也是防火墙规则的名字，改了会给老服务器重复加规则
    Name = 'SLATT团队'; Title = 'JMSL 服务器部署器（SLATT团队定制版）'
    Partner = @{ dark = 'pair-dark.png'; light = 'pair-light.png' }; Note = 'SLATT团队定制版'
    # 字标的线条、填充和金色部分（画布 358×100），不写就显示 logo.png 加名字
    Wordmark = @{
        Line = 'M5.5 62V79.5L20.5 94.5H45.5L60.5 79.5V0M95.5 100V0M168.5 100V0M268 5.5H218.5L203.5 20.5V35L218.5 50H247.5L262.5 65V79.5L247.5 94.5H198M297.5 0V100'
        Fill = 'M98 0H104L132 47L160 0H166V9L132 63L98 9Z'
        Gold = 'M307 94.5H358'
    }
    Author = 'https://github.com/Jinkra'
    # 新建的数据库和账号叫什么；deploy 里有这个文件就导入
    Database = 'slatt'; Dump = 'slatt.sql'
    # 更新：定制版走自己的通道，标签 slatt 的发行版里固定放着最新的 latest.json，不会收到公共版。{0} 是版本号
    Repo = 'Jinkra/JMSL'
    Latest = 'https://github.com/Jinkra/JMSL/releases/download/slatt/latest.json'
    Api = ''
    Package = 'JMSL-SLATT-{0}.zip'; Page = 'https://github.com/Jinkra/JMSL/releases/tag/slatt-v{0}'
}
