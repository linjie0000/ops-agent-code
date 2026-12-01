# test/conftest.py
import sys
import os

# 数据流转：获取当前 conftest.py 所在的绝对路径 -> 取其上一级（即项目根目录） -> 插入到 sys.path 的首位
#(原理：pytest 只要看到 conftest.py，就会先执行里面的代码。这行代码强行告诉 Python：“把上一级目录也加进搜索范围里”。)
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))