# 这个版本的名字和更新来源。定制版只换这个文件和 logo.png
$Brand = @{
    Name = 'SLATT团队'; Title = 'SLATT团队服务器部署器'
    Author = 'https://jinkra.slatt.cn'
    # 新建的数据库和账号叫什么；deploy 里有这个文件就导入
    Database = 'slatt'; Dump = 'slatt.sql'
    # 更新：定制版固定放在标签为 slatt 的发行版里，不会收到公共版。{0} 是版本号
    Repo = 'Jinkra/JMSL'
    Latest = 'https://github.com/Jinkra/JMSL/releases/download/slatt/latest.json'
    Api = ''
    Package = 'JMSL-SLATT-{0}.zip'; Page = 'https://github.com/Jinkra/JMSL/releases/tag/slatt'
}
