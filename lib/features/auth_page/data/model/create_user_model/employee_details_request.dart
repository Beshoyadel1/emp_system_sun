class EmployeeDetailsRequest {
  final int? id;
  final int? provid;
  final String? jobname;
  final String? joblatinname;
  final int? branchid;

  const EmployeeDetailsRequest({
    this.id,
    this.provid,
    this.jobname,
    this.joblatinname,
    this.branchid,
  });
  factory EmployeeDetailsRequest.fromJson(Map<String, dynamic> json) {
    final fields = json.map((key, value) => MapEntry(key.toLowerCase(), value));
    return EmployeeDetailsRequest(
      id: int.tryParse('${fields['id']}'),
      provid: int.tryParse('${fields['provid']}'),
      jobname: fields['jobname']?.toString(),
      joblatinname: fields['joblatinname']?.toString(),
      branchid: int.tryParse('${fields['branchid']}'),
    );
  }

  Map<String, dynamic> toJson() => {
        "id": id ?? 0,
        "provid": provid ?? 0,
        "jobname": jobname ?? "",
        "joblatinname": joblatinname ?? "",
        "branchid": branchid ?? 0,
      };
}
